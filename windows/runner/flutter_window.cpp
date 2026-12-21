#include "flutter_window.h"

#include <commdlg.h>
#include <dwmapi.h>
#include <ole2.h>
#include <shellapi.h>
#include <shobjidl.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <array>
#include <atomic>
#include <cwctype>
#include <optional>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

namespace {

// Inform Windows Explorer explicitly when entering or leaving borderless
// fullscreen so the taskbar (including auto-hide and Shell_TrayWnd z-order)
// restores immediately on F11 exit.
void NotifyTaskbarFullscreen(HWND hwnd, bool fullscreen) {
  ITaskbarList2* taskbar = nullptr;
  if (SUCCEEDED(::CoCreateInstance(CLSID_TaskbarList, nullptr,
                                   CLSCTX_INPROC_SERVER,
                                   IID_PPV_ARGS(&taskbar))) &&
      taskbar != nullptr) {
    if (SUCCEEDED(taskbar->HrInit())) {
      taskbar->MarkFullscreenWindow(hwnd, fullscreen ? TRUE : FALSE);
    }
    taskbar->Release();
  }
}

// Suppresses DWM maximize/restore stretch animations while toggling F11 so the
// Flutter swapchain transitions in a single atomic resize without bottom-strip
// corruption or double-blit flicker.
class ScopedDisableDwmTransitions {
 public:
  explicit ScopedDisableDwmTransitions(HWND hwnd) : hwnd_(hwnd) {
    const BOOL disable = TRUE;
    DwmSetWindowAttribute(hwnd_, DWMWA_TRANSITIONS_FORCEDISABLED, &disable,
                          sizeof(disable));
  }
  ~ScopedDisableDwmTransitions() {
    const BOOL disable = FALSE;
    DwmSetWindowAttribute(hwnd_, DWMWA_TRANSITIONS_FORCEDISABLED, &disable,
                          sizeof(disable));
  }

 private:
  HWND hwnd_;
};

void SyncChildBoundsIfNeeded(HWND parent, HWND child, const RECT& target) {
  if (!parent || !child) return;
  RECT current = {};
  if (GetWindowRect(child, &current)) {
    MapWindowPoints(HWND_DESKTOP, parent, reinterpret_cast<POINT*>(&current),
                    2);
    if (current.left == target.left && current.top == target.top &&
        current.right == target.right && current.bottom == target.bottom) {
      return;
    }
  }
  MoveWindow(child, target.left, target.top, target.right - target.left,
             target.bottom - target.top, TRUE);
}

std::string WideToUtf8(const std::wstring& wide) {
  if (wide.empty()) return {};
  const int utf8_len = ::WideCharToMultiByte(
      CP_UTF8, 0, wide.c_str(), static_cast<int>(wide.size()), nullptr, 0,
      nullptr, nullptr);
  if (utf8_len <= 0) return {};
  std::string out(static_cast<size_t>(utf8_len), '\0');
  ::WideCharToMultiByte(CP_UTF8, 0, wide.c_str(), static_cast<int>(wide.size()),
                        out.data(), utf8_len, nullptr, nullptr);
  return out;
}

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return {};
  const int wide_len = ::MultiByteToWideChar(
      CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()), nullptr, 0);
  if (wide_len <= 0) return {};
  std::wstring out(static_cast<size_t>(wide_len), L'\0');
  ::MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), static_cast<int>(utf8.size()),
                        out.data(), wide_len);
  return out;
}

bool IsSafeHttpsUrl(const std::string& url) {
  constexpr const char kPrefix[] = "https://";
  if (url.size() <= sizeof(kPrefix) - 1 || url.size() > 2048) return false;
  if (url.compare(0, sizeof(kPrefix) - 1, kPrefix) != 0) return false;
  for (unsigned char ch : url) {
    if (ch <= 0x20 || ch == 0x7F || ch == '"' || ch == '\'' || ch == '<' ||
        ch == '>') {
      return false;
    }
  }
  return true;
}

bool HasImageExtension(const std::wstring& path) {
  const size_t dot = path.find_last_of(L'.');
  if (dot == std::wstring::npos || dot + 1 >= path.size()) return false;
  std::wstring ext = path.substr(dot);
  std::transform(ext.begin(), ext.end(), ext.begin(),
                 [](wchar_t c) { return static_cast<wchar_t>(::towlower(c)); });
  return ext == L".png" || ext == L".jpg" || ext == L".jpeg" ||
         ext == L".webp" || ext == L".gif";
}

std::vector<std::wstring> ExtractDroppedWidePaths(IDataObject* data_object) {
  std::vector<std::wstring> paths;
  if (!data_object) return paths;

  FORMATETC fmt = {CF_HDROP, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
  STGMEDIUM stg = {};
  if (FAILED(data_object->GetData(&fmt, &stg))) {
    return paths;
  }

  if (stg.tymed == TYMED_HGLOBAL && stg.hGlobal != nullptr) {
    HDROP hdrop = static_cast<HDROP>(::GlobalLock(stg.hGlobal));
    if (hdrop != nullptr) {
      const UINT count = ::DragQueryFileW(hdrop, 0xFFFFFFFF, nullptr, 0);
      paths.reserve(count);
      for (UINT i = 0; i < count; ++i) {
        const UINT len = ::DragQueryFileW(hdrop, i, nullptr, 0);
        if (len == 0) continue;
        std::wstring buf(static_cast<size_t>(len), L'\0');
        if (::DragQueryFileW(hdrop, i, buf.data(), len + 1) > 0) {
          paths.push_back(std::move(buf));
        }
      }
      ::GlobalUnlock(stg.hGlobal);
    }
  }
  ::ReleaseStgMedium(&stg);
  return paths;
}

bool HasSupportedImageDrop(IDataObject* data_object) {
  const auto paths = ExtractDroppedWidePaths(data_object);
  for (const auto& path : paths) {
    if (HasImageExtension(path)) return true;
  }
  return false;
}

}  // namespace

class WindowFileDropTarget final : public IDropTarget {
 public:
  WindowFileDropTarget(
      HWND view_hwnd,
      flutter::MethodChannel<flutter::EncodableValue>* channel)
      : view_hwnd_(view_hwnd), channel_(channel) {}

  void SetEnabled(bool enabled) {
    enabled_ = enabled;
    if (!enabled_) {
      drag_active_ = false;
      drag_has_supported_ = false;
    }
  }

  void Detach() {
    enabled_ = false;
    drag_active_ = false;
    drag_has_supported_ = false;
    channel_ = nullptr;
    view_hwnd_ = nullptr;
  }

  // IUnknown:
  HRESULT STDMETHODCALLTYPE QueryInterface(REFIID riid,
                                           void** ppv_object) override {
    if (!ppv_object) return E_POINTER;
    if (riid == IID_IUnknown || riid == IID_IDropTarget) {
      *ppv_object = static_cast<IDropTarget*>(this);
      AddRef();
      return S_OK;
    }
    *ppv_object = nullptr;
    return E_NOINTERFACE;
  }

  ULONG STDMETHODCALLTYPE AddRef() override {
    return static_cast<ULONG>(++ref_count_);
  }

  ULONG STDMETHODCALLTYPE Release() override {
    const ULONG next = static_cast<ULONG>(--ref_count_);
    if (next == 0) {
      delete this;
    }
    return next;
  }

  // IDropTarget:
  HRESULT STDMETHODCALLTYPE DragEnter(IDataObject* data_object,
                                      DWORD /*key_state*/,
                                      POINTL pt,
                                      DWORD* effect) override {
    if (!effect) return E_INVALIDARG;
    if (!enabled_ || !channel_ || !view_hwnd_) {
      drag_active_ = false;
      drag_has_supported_ = false;
      *effect = DROPEFFECT_NONE;
      return S_OK;
    }
    const auto wide_paths = ExtractDroppedWidePaths(data_object);
    if (wide_paths.empty()) {
      drag_active_ = false;
      drag_has_supported_ = false;
      *effect = DROPEFFECT_NONE;
      return S_OK;
    }
    drag_active_ = true;
    drag_has_supported_ = HasSupportedImageDrop(data_object);
    *effect = drag_has_supported_ ? DROPEFFECT_COPY : DROPEFFECT_NONE;
    NotifyWithPaths("onFileDragEnter", pt, wide_paths);
    return S_OK;
  }

  HRESULT STDMETHODCALLTYPE DragOver(DWORD /*key_state*/,
                                     POINTL pt,
                                     DWORD* effect) override {
    if (!effect) return E_INVALIDARG;
    if (!enabled_ || !drag_active_ || !channel_ || !view_hwnd_) {
      *effect = DROPEFFECT_NONE;
      return S_OK;
    }
    *effect = drag_has_supported_ ? DROPEFFECT_COPY : DROPEFFECT_NONE;
    NotifyPoint("onFileDragUpdate", pt);
    return S_OK;
  }

  HRESULT STDMETHODCALLTYPE DragLeave() override {
    drag_has_supported_ = false;
    if (drag_active_ && channel_) {
      drag_active_ = false;
      channel_->InvokeMethod("onFileDragLeave", nullptr);
    } else {
      drag_active_ = false;
    }
    return S_OK;
  }

  HRESULT STDMETHODCALLTYPE Drop(IDataObject* data_object,
                                 DWORD /*key_state*/,
                                 POINTL pt,
                                 DWORD* effect) override {
    if (!effect) return E_INVALIDARG;
    drag_active_ = false;
    drag_has_supported_ = false;
    if (!enabled_ || !channel_ || !view_hwnd_) {
      *effect = DROPEFFECT_NONE;
      return S_OK;
    }
    const auto wide_paths = ExtractDroppedWidePaths(data_object);
    if (wide_paths.empty()) {
      *effect = DROPEFFECT_NONE;
      return S_OK;
    }
    const bool has_supported = HasSupportedImageDrop(data_object);
    *effect = has_supported ? DROPEFFECT_COPY : DROPEFFECT_NONE;
    NotifyWithPaths("onFileDrop", pt, wide_paths);
    return S_OK;
  }

 private:
  ~WindowFileDropTarget() = default;

  std::pair<double, double> ToLogicalPoint(POINTL pt) const {
    POINT client_pt = {pt.x, pt.y};
    if (view_hwnd_) {
      ::ScreenToClient(view_hwnd_, &client_pt);
    }
    UINT dpi = view_hwnd_ ? ::GetDpiForWindow(view_hwnd_) : 96;
    if (dpi == 0) dpi = 96;
    const double scale = static_cast<double>(dpi) / 96.0;
    return {static_cast<double>(client_pt.x) / scale,
            static_cast<double>(client_pt.y) / scale};
  }

  void NotifyPoint(const char* method, POINTL pt) {
    if (!channel_) return;
    const auto [lx, ly] = ToLogicalPoint(pt);
    flutter::EncodableMap args;
    args[flutter::EncodableValue("x")] = flutter::EncodableValue(lx);
    args[flutter::EncodableValue("y")] = flutter::EncodableValue(ly);
    channel_->InvokeMethod(
        method, std::make_unique<flutter::EncodableValue>(std::move(args)));
  }

  void NotifyWithPaths(const char* method,
                       POINTL pt,
                       const std::vector<std::wstring>& wide_paths) {
    if (!channel_) return;
    const auto [lx, ly] = ToLogicalPoint(pt);
    flutter::EncodableList encoded_paths;
    encoded_paths.reserve(wide_paths.size());
    for (const auto& p : wide_paths) {
      encoded_paths.push_back(flutter::EncodableValue(WideToUtf8(p)));
    }
    flutter::EncodableMap args;
    args[flutter::EncodableValue("x")] = flutter::EncodableValue(lx);
    args[flutter::EncodableValue("y")] = flutter::EncodableValue(ly);
    args[flutter::EncodableValue("paths")] =
        flutter::EncodableValue(std::move(encoded_paths));
    channel_->InvokeMethod(
        method, std::make_unique<flutter::EncodableValue>(std::move(args)));
  }

  std::atomic<ULONG> ref_count_{1};
  HWND view_hwnd_ = nullptr;
  flutter::MethodChannel<flutter::EncodableValue>* channel_ = nullptr;
  bool enabled_ = false;
  bool drag_active_ = false;
  bool drag_has_supported_ = false;
};

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetupWindowChannel();
  SetupGoogleAuthChannel();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  SetupFileDropTarget();

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::SetupWindowChannel() {
  meter_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "ytmusic_client/audio_meter",
          &flutter::StandardMethodCodec::GetInstance());
  meter_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() == "getAudioPeak") {
          double level = local_meter_.Read(GetCurrentProcessId());
          if (level < 0) {
            local_meter_.Stop();
            level = 0.0;
          }
          result->Success(flutter::EncodableValue(level));
        } else if (call.method_name() == "stopAudioMeter" ||
                   call.method_name() == "startAudioMeter") {
          local_meter_.Stop();
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  window_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "ytmusic_client/window",
          &flutter::StandardMethodCodec::GetInstance());

  window_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "toggleFullscreen") {
          SetFullscreen(!is_fullscreen_);
          result->Success(flutter::EncodableValue(is_fullscreen_));
        } else if (call.method_name() == "setFullscreen") {
          const auto* value = std::get_if<bool>(call.arguments());
          if (!value) {
            result->Error("INVALID_ARGS", "Expected bool argument");
            return;
          }
          SetFullscreen(*value);
          result->Success(flutter::EncodableValue(is_fullscreen_));
        } else if (call.method_name() == "isFullscreen") {
          result->Success(flutter::EncodableValue(is_fullscreen_));
        } else if (call.method_name() == "pickImageFile") {
          auto picked = PickImageFile();
          if (picked.has_value()) {
            result->Success(flutter::EncodableValue(*picked));
          } else {
            result->Success();
          }
        } else if (call.method_name() == "setFileDropEnabled") {
          const auto* enabled = std::get_if<bool>(call.arguments());
          if (drop_target_ != nullptr) {
            drop_target_->SetEnabled(enabled != nullptr && *enabled);
          }
          result->Success();
        } else if (call.method_name() == "openExternalUrl") {
          const auto* url = std::get_if<std::string>(call.arguments());
          if (!url || !IsSafeHttpsUrl(*url)) {
            result->Error("INVALID_URL", "Expected a valid https:// URL");
            return;
          }
          const std::wstring wide_url = Utf8ToWide(*url);
          const HINSTANCE launched =
              ::ShellExecuteW(GetHandle(), L"open", wide_url.c_str(), nullptr,
                              nullptr, SW_SHOWNORMAL);
          const bool ok = reinterpret_cast<INT_PTR>(launched) > 32;
          result->Success(flutter::EncodableValue(ok));
        } else {
          result->NotImplemented();
        }
      });
}

void FlutterWindow::SetupGoogleAuthChannel() {
  google_auth_window_ = std::make_unique<GoogleAuthWindow>();
  google_auth_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "sona/google_auth",
          &flutter::StandardMethodCodec::GetInstance());

  google_auth_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "signIn") {
          std::string title;
          if (const auto* args =
                  std::get_if<flutter::EncodableMap>(call.arguments())) {
            const auto it = args->find(flutter::EncodableValue("title"));
            if (it != args->end()) {
              if (const auto* str = std::get_if<std::string>(&it->second)) {
                title = *str;
              }
            }
          }
          google_auth_window_->Launch(GetHandle(), title, std::move(result));
        } else {
          result->NotImplemented();
        }
      });
}

void FlutterWindow::SetupFileDropTarget() {
  if (!flutter_controller_ || !flutter_controller_->view() || !window_channel_) {
    return;
  }
  HWND view_hwnd = flutter_controller_->view()->GetNativeWindow();
  if (!view_hwnd) return;

  drop_target_ = new WindowFileDropTarget(view_hwnd, window_channel_.get());
  HRESULT hr = ::RegisterDragDrop(view_hwnd, drop_target_);
  if (hr == DRAGDROP_E_ALREADYREGISTERED) {
    ::RevokeDragDrop(view_hwnd);
    hr = ::RegisterDragDrop(view_hwnd, drop_target_);
  }
  if (SUCCEEDED(hr)) {
    drop_target_hwnd_ = view_hwnd;
  } else {
    drop_target_->Detach();
    drop_target_->Release();
    drop_target_ = nullptr;
  }
}

void FlutterWindow::TeardownFileDropTarget() {
  if (drop_target_hwnd_ != nullptr) {
    ::RevokeDragDrop(drop_target_hwnd_);
    drop_target_hwnd_ = nullptr;
  }
  if (drop_target_ != nullptr) {
    drop_target_->Detach();
    drop_target_->Release();
    drop_target_ = nullptr;
  }
}

void FlutterWindow::SetFullscreen(bool fullscreen) {
  HWND hwnd = GetHandle();
  if (!hwnd || is_fullscreen_ == fullscreen) {
    return;
  }

  ScopedDisableDwmTransitions no_dwm_transitions(hwnd);

  if (fullscreen) {
    saved_window_placement_.length = sizeof(WINDOWPLACEMENT);
    GetWindowPlacement(hwnd, &saved_window_placement_);
    saved_was_maximized_ =
        (IsZoomed(hwnd) != FALSE) ||
        (saved_window_placement_.showCmd == SW_SHOWMAXIMIZED);
    saved_style_ = GetWindowLongPtr(hwnd, GWL_STYLE);
    saved_ex_style_ = GetWindowLongPtr(hwnd, GWL_EXSTYLE);

    MONITORINFO mi = {sizeof(MONITORINFO)};
    if (GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST),
                       &mi)) {
      const LONG_PTR fullscreen_style =
          (saved_style_ & ~(WS_CAPTION | WS_THICKFRAME | WS_MINIMIZEBOX |
                            WS_MAXIMIZEBOX | WS_SYSMENU | WS_MAXIMIZE)) |
          WS_POPUP;
      const LONG_PTR fullscreen_ex_style =
          saved_ex_style_ & ~(WS_EX_DLGMODALFRAME | WS_EX_WINDOWEDGE |
                              WS_EX_CLIENTEDGE | WS_EX_STATICEDGE);

      SetWindowLongPtr(hwnd, GWL_STYLE, fullscreen_style);
      SetWindowLongPtr(hwnd, GWL_EXSTYLE, fullscreen_ex_style);

      const int width = mi.rcMonitor.right - mi.rcMonitor.left;
      const int height = mi.rcMonitor.bottom - mi.rcMonitor.top;
      SetWindowPos(hwnd, HWND_TOP, mi.rcMonitor.left, mi.rcMonitor.top, width,
                   height,
                   SWP_NOOWNERZORDER | SWP_FRAMECHANGED | SWP_NOCOPYBITS |
                       SWP_SHOWWINDOW);
      NotifyTaskbarFullscreen(hwnd, true);

      if (flutter_controller_ && flutter_controller_->view()) {
        RECT full_rect = {0, 0, width, height};
        SyncChildBoundsIfNeeded(
            hwnd, flutter_controller_->view()->GetNativeWindow(), full_rect);
        flutter_controller_->ForceRedraw();
      }
      is_fullscreen_ = true;
    }
  } else {
    // Release Shell fullscreen suppression before geometry restore so Explorer
    // brings the taskbar back concurrently without a delayed bottom-strip pop.
    NotifyTaskbarFullscreen(hwnd, false);

    // Strip WS_MAXIMIZE before restoring styles so SetWindowPlacement performs
    // ONE single atomic maximize transition constrained to monitor.rcWork
    // via WM_GETMINMAXINFO (avoiding double swapchain resizes and bottom-bar
    // pixel smearing).
    const LONG_PTR restored_style = saved_style_ & ~WS_MAXIMIZE;
    SetWindowLongPtr(hwnd, GWL_STYLE, restored_style);
    SetWindowLongPtr(hwnd, GWL_EXSTYLE, saved_ex_style_);

    MONITORINFO mi = {sizeof(MONITORINFO)};
    const bool has_monitor =
        GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST),
                       &mi) != FALSE;

    if (saved_was_maximized_) {
      WINDOWPLACEMENT wp = saved_window_placement_;
      wp.length = sizeof(WINDOWPLACEMENT);
      wp.showCmd = SW_SHOWMAXIMIZED;
      if (has_monitor) {
        wp.ptMaxPosition = {mi.rcWork.left - mi.rcMonitor.left,
                            mi.rcWork.top - mi.rcMonitor.top};
      }
      SetWindowPlacement(hwnd, &wp);
      SetWindowPos(hwnd, HWND_NOTOPMOST, 0, 0, 0, 0,
                   SWP_NOMOVE | SWP_NOSIZE | SWP_NOOWNERZORDER |
                       SWP_FRAMECHANGED | SWP_NOCOPYBITS | SWP_SHOWWINDOW);

      // Defensive guard: only resize explicitly if Windows left the frame
      // covering full rcMonitor over a visible taskbar.
      if (has_monitor) {
        const RECT& work = mi.rcWork;
        const bool work_smaller_than_monitor =
            work.left != mi.rcMonitor.left || work.top != mi.rcMonitor.top ||
            work.right != mi.rcMonitor.right ||
            work.bottom != mi.rcMonitor.bottom;
        RECT actual = {};
        if (work_smaller_than_monitor && GetWindowRect(hwnd, &actual) &&
            actual.left <= mi.rcMonitor.left &&
            actual.top <= mi.rcMonitor.top &&
            actual.right >= mi.rcMonitor.right &&
            actual.bottom >= mi.rcMonitor.bottom) {
          SetWindowPos(hwnd, HWND_NOTOPMOST, work.left, work.top,
                       work.right - work.left, work.bottom - work.top,
                       SWP_NOOWNERZORDER | SWP_FRAMECHANGED | SWP_NOCOPYBITS |
                           SWP_SHOWWINDOW);
        }
      }
    } else {
      WINDOWPLACEMENT wp = saved_window_placement_;
      wp.length = sizeof(WINDOWPLACEMENT);
      if (wp.showCmd == SW_SHOWMAXIMIZED) {
        wp.showCmd = SW_SHOWNORMAL;
      }
      SetWindowPlacement(hwnd, &wp);
      SetWindowPos(hwnd, HWND_NOTOPMOST, 0, 0, 0, 0,
                   SWP_NOMOVE | SWP_NOSIZE | SWP_NOOWNERZORDER |
                       SWP_FRAMECHANGED | SWP_NOCOPYBITS | SWP_SHOWWINDOW);
    }

    NotifyTaskbarFullscreen(hwnd, false);

    if (flutter_controller_ && flutter_controller_->view()) {
      RECT rect = GetClientArea();
      SyncChildBoundsIfNeeded(
          hwnd, flutter_controller_->view()->GetNativeWindow(), rect);
      flutter_controller_->ForceRedraw();
    }
    RedrawWindow(hwnd, nullptr, nullptr,
                 RDW_INVALIDATE | RDW_UPDATENOW | RDW_FRAME);
    is_fullscreen_ = false;
  }
}

std::optional<std::string> FlutterWindow::PickImageFile() {
  std::array<wchar_t, 4096> file_buffer = {};
  OPENFILENAMEW ofn = {};
  ofn.lStructSize = sizeof(OPENFILENAMEW);
  ofn.hwndOwner = GetHandle();
  ofn.lpstrFilter =
      L"Image & GIF Files (*.png;*.jpg;*.jpeg;*.webp;*.gif)\0"
      L"*.png;*.jpg;*.jpeg;*.webp;*.gif\0"
      L"All Files (*.*)\0*.*\0\0";
  ofn.lpstrFile = file_buffer.data();
  ofn.nMaxFile = static_cast<DWORD>(file_buffer.size());
  ofn.Flags = OFN_PATHMUSTEXIST | OFN_FILEMUSTEXIST | OFN_NOCHANGEDIR;

  if (!GetOpenFileNameW(&ofn)) {
    return std::nullopt;
  }

  const int utf8_len = WideCharToMultiByte(
      CP_UTF8, 0, file_buffer.data(), -1, nullptr, 0, nullptr, nullptr);
  if (utf8_len <= 1) {
    return std::nullopt;
  }

  std::string utf8_path(static_cast<size_t>(utf8_len - 1), '\0');
  WideCharToMultiByte(CP_UTF8, 0, file_buffer.data(), -1, utf8_path.data(),
                      utf8_len, nullptr, nullptr);
  return utf8_path;
}

void FlutterWindow::OnDestroy() {
  TeardownFileDropTarget();
  local_meter_.Stop();
  meter_channel_ = nullptr;
  if (google_auth_window_) {
    google_auth_window_->Close();
    google_auth_window_ = nullptr;
  }
  google_auth_channel_ = nullptr;
  window_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_CLOSE:
      if (google_auth_window_) {
        google_auth_window_->Close();
        google_auth_window_ = nullptr;
      }
      // Drain queued WebView2/CoreMessaging STA teardown messages before
      // DestroyWindow + PostQuitMessage exit the message pump.
      for (int i = 0; i < 64; ++i) {
        MSG pending = {};
        if (!::PeekMessageW(&pending, nullptr, 0, 0, PM_REMOVE)) {
          break;
        }
        if (pending.message == WM_QUIT) {
          ::PostQuitMessage(static_cast<int>(pending.wParam));
          break;
        }
        ::TranslateMessage(&pending);
        ::DispatchMessageW(&pending);
      }
      break;
    case WM_FONTCHANGE:
      if (flutter_controller_ && flutter_controller_->engine()) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}

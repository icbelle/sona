#include "taskbar_controls.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

namespace {

enum class MediaGlyph { kPrevious, kPlay, kPause, kNext };

bool PointInRect(double x, double y, double x0, double y0, double x1,
                 double y1) {
  return x >= x0 && x <= x1 && y >= y0 && y <= y1;
}

// Signed area test for a 2D triangle (supports either winding).
bool PointInTriangle(double px, double py, double ax, double ay, double bx,
                     double by, double cx, double cy) {
  const double d1 = (px - bx) * (ay - by) - (ax - bx) * (py - by);
  const double d2 = (px - cx) * (by - cy) - (bx - cx) * (py - cy);
  const double d3 = (px - ax) * (cy - ay) - (cx - ax) * (py - ay);
  const bool has_neg = (d1 < 0.0) || (d2 < 0.0) || (d3 < 0.0);
  const bool has_pos = (d1 > 0.0) || (d2 > 0.0) || (d3 > 0.0);
  return !(has_neg && has_pos);
}

bool SampleMediaGlyph(MediaGlyph glyph, double x, double y) {
  switch (glyph) {
    case MediaGlyph::kPlay:
      // Optically centered right-pointing triangle.
      return PointInTriangle(x, y, 0.27, 0.16, 0.27, 0.84, 0.82, 0.50);
    case MediaGlyph::kPause:
      return PointInRect(x, y, 0.24, 0.18, 0.41, 0.82) ||
             PointInRect(x, y, 0.59, 0.18, 0.76, 0.82);
    case MediaGlyph::kPrevious:
      return PointInRect(x, y, 0.16, 0.19, 0.28, 0.81) ||
             PointInTriangle(x, y, 0.30, 0.50, 0.82, 0.19, 0.82, 0.81);
    case MediaGlyph::kNext:
      return PointInTriangle(x, y, 0.18, 0.19, 0.18, 0.81, 0.70, 0.50) ||
             PointInRect(x, y, 0.72, 0.19, 0.84, 0.81);
  }
  return false;
}

// Renders a crisp, 4x4 supersampled 32-bit ARGB HICON for a Windows taskbar
// thumbnail button without external image assets or runtime dependencies.
HICON CreateMediaGlyphIcon(MediaGlyph glyph, int size_px) {
  if (size_px <= 0) return nullptr;

  BITMAPV5HEADER bi = {};
  bi.bV5Size = sizeof(BITMAPV5HEADER);
  bi.bV5Width = size_px;
  bi.bV5Height = -size_px;  // Top-down DIB.
  bi.bV5Planes = 1;
  bi.bV5BitCount = 32;
  bi.bV5Compression = BI_BITFIELDS;
  bi.bV5RedMask = 0x00FF0000;
  bi.bV5GreenMask = 0x0000FF00;
  bi.bV5BlueMask = 0x000000FF;
  bi.bV5AlphaMask = 0xFF000000;

  void* bits = nullptr;
  HDC screen_dc = ::GetDC(nullptr);
  if (!screen_dc) return nullptr;

  HBITMAP color_bmp =
      ::CreateDIBSection(screen_dc, reinterpret_cast<BITMAPINFO*>(&bi),
                         DIB_RGB_COLORS, &bits, nullptr, 0);
  ::ReleaseDC(nullptr, screen_dc);
  if (!color_bmp || !bits) {
    if (color_bmp) ::DeleteObject(color_bmp);
    return nullptr;
  }

  auto* pixels = static_cast<uint8_t*>(bits);
  constexpr int kSamples = 4;
  constexpr double kInvSamples = 1.0 / static_cast<double>(kSamples * kSamples);
  constexpr uint8_t kR = 245;
  constexpr uint8_t kG = 245;
  constexpr uint8_t kB = 248;

  for (int py = 0; py < size_px; ++py) {
    for (int px = 0; px < size_px; ++px) {
      int hits = 0;
      for (int sy = 0; sy < kSamples; ++sy) {
        const double ny =
            (static_cast<double>(py) + (static_cast<double>(sy) + 0.5) / kSamples) /
            static_cast<double>(size_px);
        for (int sx = 0; sx < kSamples; ++sx) {
          const double nx =
              (static_cast<double>(px) + (static_cast<double>(sx) + 0.5) / kSamples) /
              static_cast<double>(size_px);
          if (SampleMediaGlyph(glyph, nx, ny)) {
            ++hits;
          }
        }
      }
      const size_t offset =
          (static_cast<size_t>(py) * static_cast<size_t>(size_px) +
           static_cast<size_t>(px)) *
          4;
      const uint8_t alpha = static_cast<uint8_t>(
          std::clamp(static_cast<int>(std::lround(hits * kInvSamples * 255.0)),
                     0, 255));
      if (alpha == 0) {
        pixels[offset + 0] = 0;
        pixels[offset + 1] = 0;
        pixels[offset + 2] = 0;
        pixels[offset + 3] = 0;
      } else {
        // Straight BGRA for 32bpp Win32 icon with alpha channel.
        pixels[offset + 0] = kB;
        pixels[offset + 1] = kG;
        pixels[offset + 2] = kR;
        pixels[offset + 3] = alpha;
      }
    }
  }

  // All-zero 1bpp AND mask so Windows uses the 32bpp alpha channel cleanly.
  const int stride = ((size_px + 15) / 16) * 2;
  std::vector<uint8_t> mask_bits(static_cast<size_t>(stride) * size_px, 0);
  HBITMAP mask_bmp =
      ::CreateBitmap(size_px, size_px, 1, 1, mask_bits.data());

  HICON icon = nullptr;
  if (mask_bmp) {
    ICONINFO ii = {};
    ii.fIcon = TRUE;
    ii.hbmMask = mask_bmp;
    ii.hbmColor = color_bmp;
    icon = ::CreateIconIndirect(&ii);
    ::DeleteObject(mask_bmp);
  }
  ::DeleteObject(color_bmp);
  return icon;
}

void CopyTooltip(wchar_t (&dest)[260], const std::wstring& value) {
  std::memset(dest, 0, sizeof(dest));
  if (value.empty()) return;
  const size_t count = std::min<size_t>(value.size(), 259);
  std::memcpy(dest, value.data(), count * sizeof(wchar_t));
  dest[count] = L'\0';
}

}  // namespace

TaskbarControlsManager::~TaskbarControlsManager() { Destroy(); }

void TaskbarControlsManager::Attach(HWND hwnd) {
  hwnd_ = hwnd;
  if (!hwnd_) return;
  wm_taskbar_button_created_ =
      ::RegisterWindowMessageW(L"TaskbarButtonCreated");
  if (wm_taskbar_button_created_ != 0) {
    ::ChangeWindowMessageFilterEx(hwnd_, wm_taskbar_button_created_,
                                  MSGFLT_ALLOW, nullptr);
  }
}

bool TaskbarControlsManager::IsTaskbarButtonCreatedMessage(
    UINT message) const noexcept {
  return wm_taskbar_button_created_ != 0 &&
         message == wm_taskbar_button_created_;
}

void TaskbarControlsManager::OnTaskbarButtonCreated() {
  if (!hwnd_) return;
  // Explorer may have restarted; drop any stale COM proxy and re-register.
  if (taskbar_) {
    taskbar_->Release();
    taskbar_ = nullptr;
  }
  buttons_added_ = false;
  ApplyButtons();
}

void TaskbarControlsManager::OnDpiChanged() {
  if (!hwnd_ || !buttons_added_) return;
  EnsureIconsForCurrentDpi();
  ApplyButtons();
}

void TaskbarControlsManager::UpdateState(const TaskbarMediaState& state) {
  state_ = state;
  if (!hwnd_) return;
  if (!buttons_added_ && !::IsWindowVisible(hwnd_)) {
    // Wait for TaskbarButtonCreated after ShowWindow() instead of failing early.
    return;
  }
  ApplyButtons();
}

std::optional<std::string> TaskbarControlsManager::ActionForButtonId(
    UINT button_id) const {
  switch (button_id) {
    case kButtonPrevious:
      return std::string("previous");
    case kButtonPlayPause:
      return std::string("playPause");
    case kButtonNext:
      return std::string("next");
    default:
      return std::nullopt;
  }
}

void TaskbarControlsManager::Destroy() {
  DestroyIcons();
  if (taskbar_) {
    taskbar_->Release();
    taskbar_ = nullptr;
  }
  buttons_added_ = false;
  hwnd_ = nullptr;
}

bool TaskbarControlsManager::EnsureTaskbarInterface() {
  if (taskbar_) return true;
  ITaskbarList3* created = nullptr;
  if (FAILED(::CoCreateInstance(CLSID_TaskbarList, nullptr,
                                CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(&created))) ||
      !created) {
    return false;
  }
  if (FAILED(created->HrInit())) {
    created->Release();
    return false;
  }
  taskbar_ = created;
  return true;
}

void TaskbarControlsManager::EnsureIconsForCurrentDpi() {
  UINT dpi = hwnd_ ? ::GetDpiForWindow(hwnd_) : 96;
  if (dpi == 0) dpi = 96;
  const int target_size = std::clamp(::MulDiv(16, static_cast<int>(dpi), 96),
                                     16, 48);
  if (icon_size_px_ == target_size && icon_previous_ && icon_play_ &&
      icon_pause_ && icon_next_) {
    return;
  }
  DestroyIcons();
  icon_size_px_ = target_size;
  icon_previous_ = CreateMediaGlyphIcon(MediaGlyph::kPrevious, target_size);
  icon_play_ = CreateMediaGlyphIcon(MediaGlyph::kPlay, target_size);
  icon_pause_ = CreateMediaGlyphIcon(MediaGlyph::kPause, target_size);
  icon_next_ = CreateMediaGlyphIcon(MediaGlyph::kNext, target_size);
}

void TaskbarControlsManager::DestroyIcons() {
  if (icon_previous_) {
    ::DestroyIcon(icon_previous_);
    icon_previous_ = nullptr;
  }
  if (icon_play_) {
    ::DestroyIcon(icon_play_);
    icon_play_ = nullptr;
  }
  if (icon_pause_) {
    ::DestroyIcon(icon_pause_);
    icon_pause_ = nullptr;
  }
  if (icon_next_) {
    ::DestroyIcon(icon_next_);
    icon_next_ = nullptr;
  }
  icon_size_px_ = 0;
}

void TaskbarControlsManager::ApplyButtons() {
  if (!hwnd_ || !EnsureTaskbarInterface()) return;
  EnsureIconsForCurrentDpi();
  if (!icon_previous_ || !icon_play_ || !icon_pause_ || !icon_next_) return;

  THUMBBUTTON buttons[3] = {};

  buttons[0].dwMask = THB_ICON | THB_TOOLTIP | THB_FLAGS;
  buttons[0].iId = kButtonPrevious;
  buttons[0].hIcon = icon_previous_;
  buttons[0].dwFlags = state_.can_previous ? THBF_ENABLED : THBF_DISABLED;
  CopyTooltip(buttons[0].szTip, state_.previous_tooltip);

  buttons[1].dwMask = THB_ICON | THB_TOOLTIP | THB_FLAGS;
  buttons[1].iId = kButtonPlayPause;
  buttons[1].hIcon = state_.is_playing ? icon_pause_ : icon_play_;
  buttons[1].dwFlags = state_.can_play_pause ? THBF_ENABLED : THBF_DISABLED;
  CopyTooltip(buttons[1].szTip, state_.play_pause_tooltip);

  buttons[2].dwMask = THB_ICON | THB_TOOLTIP | THB_FLAGS;
  buttons[2].iId = kButtonNext;
  buttons[2].hIcon = icon_next_;
  buttons[2].dwFlags = state_.can_next ? THBF_ENABLED : THBF_DISABLED;
  CopyTooltip(buttons[2].szTip, state_.next_tooltip);

  if (!buttons_added_) {
    if (SUCCEEDED(taskbar_->ThumbBarAddButtons(hwnd_, 3, buttons))) {
      buttons_added_ = true;
    }
  } else {
    taskbar_->ThumbBarUpdateButtons(hwnd_, 3, buttons);
  }

  if (buttons_added_) {
    const std::wstring& tip =
        state_.thumbnail_tooltip.empty() ? L"Sona" : state_.thumbnail_tooltip;
    taskbar_->SetThumbnailTooltip(hwnd_, tip.c_str());
  }
}

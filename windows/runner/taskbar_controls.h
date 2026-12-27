#ifndef RUNNER_TASKBAR_CONTROLS_H_
#define RUNNER_TASKBAR_CONTROLS_H_

#include <windows.h>
#include <shobjidl.h>

#include <optional>
#include <string>

struct TaskbarMediaState {
  bool is_playing = false;
  bool can_previous = false;
  bool can_play_pause = true;
  bool can_next = false;
  std::wstring previous_tooltip = L"Previous";
  std::wstring play_pause_tooltip = L"Play";
  std::wstring next_tooltip = L"Next";
  std::wstring thumbnail_tooltip = L"Sona";
};

// Manages native Windows taskbar thumbnail toolbar buttons
// (Previous / Play-Pause / Next) via ITaskbarList3.
// All methods must be called on the Win32 UI thread.
class TaskbarControlsManager {
 public:
  TaskbarControlsManager() = default;
  ~TaskbarControlsManager();

  TaskbarControlsManager(const TaskbarControlsManager&) = delete;
  TaskbarControlsManager& operator=(const TaskbarControlsManager&) = delete;

  // Attaches to |hwnd| and registers the TaskbarButtonCreated shell message.
  void Attach(HWND hwnd);

  // Returns true if |message| is Explorer's TaskbarButtonCreated notification.
  bool IsTaskbarButtonCreatedMessage(UINT message) const noexcept;

  // Called when Explorer creates (or recreates after restart) the taskbar item.
  void OnTaskbarButtonCreated();

  // Rebuilds DPI-scaled icons and refreshes toolbar buttons after DPI changes.
  void OnDpiChanged();

  // Updates button icons, enabled states, and tooltips from Dart playback state.
  void UpdateState(const TaskbarMediaState& state);

  // Maps a THBN_CLICKED button id back to its action key ("previous",
  // "playPause", "next").
  std::optional<std::string> ActionForButtonId(UINT button_id) const;

  // Releases COM and GDI icon resources cleanly.
  void Destroy();

 private:
  static constexpr UINT kButtonPrevious = 4001;
  static constexpr UINT kButtonPlayPause = 4002;
  static constexpr UINT kButtonNext = 4003;

  bool EnsureTaskbarInterface();
  void EnsureIconsForCurrentDpi();
  void DestroyIcons();
  void ApplyButtons();

  HWND hwnd_ = nullptr;
  UINT wm_taskbar_button_created_ = 0;
  ITaskbarList3* taskbar_ = nullptr;
  bool buttons_added_ = false;
  int icon_size_px_ = 0;
  HICON icon_previous_ = nullptr;
  HICON icon_play_ = nullptr;
  HICON icon_pause_ = nullptr;
  HICON icon_next_ = nullptr;
  TaskbarMediaState state_;
};

#endif  // RUNNER_TASKBAR_CONTROLS_H_

using System.Runtime.InteropServices;
using System.Text;
using System.Text.Json;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace SonaInstaller;

internal sealed class InstallerWindow : Form
{
    private const string PageUrl = "https://sona-installer.invalid/";
    private static readonly Color Obsidian = Color.FromArgb(255, 8, 8, 10);
    private static readonly Color Silver = Color.FromArgb(244, 244, 246);
    private readonly InstallerEngine.Location _location = InstallerEngine.FindInstallation();
    private readonly bool _autoUpdate;
    private string _directory;
    private WebView2? _web;
    private Button? _nativeClose;
    private Button? _nativeInstall;
    private Label? _nativeStatus;
    private ProgressBar? _nativeProgress;
    private bool _busy;
    private bool _pageReady;
    private bool _autoUpdateStarted;

    private readonly int _minimumInstallMs;
    internal InstallerWindow(bool autoUpdate = false, int minimumInstallMs = 7000)
    {
        _minimumInstallMs = minimumInstallMs;
        _autoUpdate = autoUpdate;
        _directory = _location.Directory;
        Text = autoUpdate ? "Sona Update" : "Sona Setup";
        AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(560, 360);
        FormBorderStyle = FormBorderStyle.None;
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Obsidian;
        // Reveal the window only after WebView2 has prepared the first logo frame.
        Opacity = 0;
        ForeColor = Silver;
        Font = new Font("Segoe UI", 10);
        Icon = Icon.ExtractAssociatedIcon(Environment.ProcessPath!);
        KeyPreview = true;
        KeyDown += (_, args) => { if (args.KeyCode == Keys.Escape && !_busy) Close(); };
    }

    protected override void OnHandleCreated(EventArgs args)
    {
        base.OnHandleCreated(args);
        if (OperatingSystem.IsWindowsVersionAtLeast(10, 0, 22000))
        {
            var preference = 2; // DWMWCP_ROUND
            DwmSetWindowAttribute(Handle, 33, ref preference, sizeof(int));
        }
    }

    protected override async void OnShown(EventArgs args)
    {
        base.OnShown(args);
        try
        {
            var web = new WebView2 { Dock = DockStyle.Fill, DefaultBackgroundColor = Obsidian };
            _web = web;
            Controls.Add(web);
            var profile = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "SonaInstaller", "WebView2");
            var environment = await CoreWebView2Environment.CreateAsync(userDataFolder: profile)
                .WaitAsync(TimeSpan.FromSeconds(8));
            if (IsDisposed) return;
            await web.EnsureCoreWebView2Async(environment).WaitAsync(TimeSpan.FromSeconds(8));
            if (IsDisposed) return;
            var core = web.CoreWebView2;
            core.Settings.AreDefaultContextMenusEnabled = false;
            core.Settings.AreDevToolsEnabled = false;
            core.Settings.AreBrowserAcceleratorKeysEnabled = false;
            core.Settings.IsStatusBarEnabled = false;
            core.NavigationStarting += (_, state) => state.Cancel = state.Uri != PageUrl;
            core.NewWindowRequested += (_, state) => state.Handled = true;
            core.WebMessageReceived += OnWebMessage;
            core.ProcessFailed += (_, _) => ShowNativeFallback();
            using var html = new StreamReader(InstallerEngine.OpenResource("Sona.Html"));
            using var emblem = InstallerEngine.OpenResource("Sona.Emblem");
            using var buffer = new MemoryStream();
            emblem.CopyTo(buffer);
            var page = Encoding.UTF8.GetBytes(html.ReadToEnd()
                .Replace("{{EMBLEM}}", Convert.ToBase64String(buffer.ToArray())));
            core.AddWebResourceRequestedFilter(PageUrl, CoreWebView2WebResourceContext.Document);
            core.WebResourceRequested += (_, request) =>
            {
                request.Response = environment.CreateWebResourceResponse(
                    new MemoryStream(page, writable: false), 200, "OK", "Content-Type: text/html; charset=utf-8");
            };
            core.Navigate(PageUrl);
            await Task.Delay(5000);
            if (!_pageReady && !IsDisposed) ShowNativeFallback();
        }
        catch (Exception error)
        {
            Program.LogError(error);
            if (!IsDisposed) ShowNativeFallback();
        }
    }

    protected override void OnFormClosing(FormClosingEventArgs args)
    {
        if (_busy && args.CloseReason == CloseReason.UserClosing) args.Cancel = true;
        base.OnFormClosing(args);
    }

    private async void OnWebMessage(object? sender, CoreWebView2WebMessageReceivedEventArgs args)
    {
        if (args.Source != PageUrl) return;
        using var message = JsonDocument.Parse(args.WebMessageAsJson);
        var root = message.RootElement;
        if (root.ValueKind != JsonValueKind.Object ||
            !root.TryGetProperty("action", out var action)) return;
        switch (action.GetString())
        {
            case "ready":
                _pageReady = true;
                Opacity = 1;
                Post(new
                {
                    kind = "ready",
                    version = InstallerEngine.Version,
                    existing = _location.Existing,
                    autoUpdate = _autoUpdate,
                    directory = _directory,
                    desktop = _location.DesktopShortcut
                });
                if (_autoUpdate && !_autoUpdateStarted && !_busy)
                {
                    _autoUpdateStarted = true;
                    await InstallAndLaunch(_location.DesktopShortcut);
                }
                break;
            case "close" when !_busy:
                Close();
                break;
            case "drag":
                DragWindow();
                break;
            case "browse" when !_busy && !_location.Existing:
                PickDirectory();
                break;
            case "install" when !_busy:
                await InstallAndLaunch(root.TryGetProperty("desktop", out var desktop) &&
                    desktop.ValueKind == JsonValueKind.True);
                break;
        }
    }

    private void Post(object message)
    {
        try
        {
            _web?.CoreWebView2?.PostWebMessageAsJson(JsonSerializer.Serialize(message));
        }
        catch (Exception error) when (error is COMException or InvalidOperationException)
        {
            Program.LogError(error);
            ShowNativeFallback();
        }
    }

    private void PickDirectory()
    {
        using var picker = new FolderBrowserDialog
        {
            Description = "Choose where to install Sona",
            UseDescriptionForTitle = true,
            SelectedPath = _directory
        };
        if (picker.ShowDialog(this) != DialogResult.OK) return;
        // Pick a parent folder and keep the app in its own subfolder.
        var selected = Path.TrimEndingDirectorySeparator(picker.SelectedPath);
        _directory = Path.GetFileName(selected).Equals("Sona", StringComparison.OrdinalIgnoreCase)
            ? selected : Path.Combine(selected, "Sona");
        Post(new { kind = "directory", directory = _directory });
        if (_nativeStatus != null) _nativeStatus.Text = _directory;
    }

    private async Task InstallAndLaunch(bool desktop)
    {
        _busy = true;
        SetNativeControls(enabled: false);
        try
        {
            var directory = _directory;
            await InstallProgress.RunAsync(_minimumInstallMs,
                report => InstallerEngine.Install(directory, desktop, closeApplications: true, report),
                ReportProgress);
            // Let the full bar paint before switching to the completion checkmark.
            await Task.Delay(150);
            Post(new { kind = "done" });
            if (_nativeStatus != null) _nativeStatus.Text = "Ready. Opening Sona…";
            await Task.Delay(1050);
            InstallerEngine.Launch(directory);
            _busy = false;
            Close();
        }
        catch (Exception error)
        {
            Program.LogError(error);
            _busy = false;
            SetNativeControls(enabled: true);
            Post(new { kind = "error", message = error.Message });
            if (_nativeStatus != null) _nativeStatus.Text = error.Message;
        }
    }

    private void ReportProgress(int value, string status)
    {
        if (IsDisposed || !_busy) return;
        Post(new { kind = "progress", value, status });
        if (_nativeStatus != null) _nativeStatus.Text = $"{status} {value}%";
        if (_nativeProgress != null) _nativeProgress.Value = value;
    }

    private void SetNativeControls(bool enabled)
    {
        if (_nativeClose != null) _nativeClose.Enabled = enabled;
        if (_nativeInstall != null) _nativeInstall.Enabled = enabled;
    }

    private void ShowNativeFallback()
    {
        if (_nativeInstall != null || IsDisposed) return;
        var web = _web;
        _web = null;
        if (web != null)
        {
            Controls.Remove(web);
            web.Dispose();
        }

        var header = new Panel { Dock = DockStyle.Top, Height = 42 };
        header.MouseDown += (_, args) => { if (args.Button == MouseButtons.Left) DragWindow(); };
        _nativeClose = CreateButton("×", light: false);
        _nativeClose.Dock = DockStyle.Right;
        _nativeClose.Width = 42;
        _nativeClose.Click += (_, _) => Close();
        header.Controls.Add(_nativeClose);

        var body = new TableLayoutPanel
        {
            Dock = DockStyle.Fill,
            Padding = new Padding(52, 16, 52, 20),
            ColumnCount = 1,
            RowCount = 6
        };
        body.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
        foreach (var height in new[] { 55, 49, 27, 35, 43, 48 })
            body.RowStyles.Add(new RowStyle(SizeType.Absolute, height));
        var title = new Label
        {
            Text = $"Sona  ·  v{InstallerEngine.Version}",
            Font = new Font("Segoe UI", 24, FontStyle.Bold),
            Dock = DockStyle.Fill,
            TextAlign = ContentAlignment.MiddleCenter
        };
        _nativeStatus = new Label
        {
            Text = _location.Existing ? "An update is ready to install." : "Your music, in one place.",
            Dock = DockStyle.Fill, TextAlign = ContentAlignment.MiddleCenter
        };
        _nativeProgress = new ProgressBar { Dock = DockStyle.Fill, Margin = new Padding(22, 8, 22, 8) };
        var desktop = new CheckBox
        {
            Text = "Create a desktop shortcut", Checked = _location.DesktopShortcut,
            AutoSize = true, Anchor = AnchorStyles.None
        };
        var browse = CreateButton("Change location", light: false);
        browse.Enabled = !_location.Existing;
        browse.Click += (_, _) => { if (!_busy) PickDirectory(); };
        _nativeInstall = CreateButton(_location.Existing ? "Update Sona" : "Install Sona", light: true);
        _nativeInstall.Click += async (_, _) =>
        {
            browse.Enabled = false;
            desktop.Enabled = false;
            await InstallAndLaunch(desktop.Checked);
            if (!IsDisposed)
            {
                browse.Enabled = !_location.Existing;
                desktop.Enabled = true;
            }
        };
        body.Controls.Add(title, 0, 0);
        body.Controls.Add(_nativeStatus, 0, 1);
        body.Controls.Add(_nativeProgress, 0, 2);
        body.Controls.Add(desktop, 0, 3);
        body.Controls.Add(browse, 0, 4);
        body.Controls.Add(_nativeInstall, 0, 5);
        Controls.Add(body);
        Controls.Add(header);
        SetNativeControls(enabled: !_busy);
        Opacity = 1;
        if (_autoUpdate && !_autoUpdateStarted && !_busy)
        {
            _autoUpdateStarted = true;
            browse.Enabled = false;
            desktop.Enabled = false;
            _ = InstallAndLaunch(_location.DesktopShortcut);
        }
    }

    private static Button CreateButton(string text, bool light)
    {
        var button = new Button
        {
            Text = text, Width = 180, Height = 34, Anchor = AnchorStyles.None,
            FlatStyle = FlatStyle.Flat, BackColor = light ? Silver : Color.FromArgb(24, 24, 29),
            ForeColor = light ? Obsidian : Silver
        };
        button.FlatAppearance.BorderSize = 0;
        return button;
    }

    private void DragWindow()
    {
        ReleaseCapture();
        SendMessage(Handle, 0x00A1, 2, IntPtr.Zero); // WM_NCLBUTTONDOWN, HTCAPTION
    }

    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr window, int attribute, ref int value, int size);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool ReleaseCapture();

    [DllImport("user32.dll", EntryPoint = "SendMessageW")]
    private static extern IntPtr SendMessage(IntPtr window, uint message, IntPtr wParam, IntPtr lParam);
}

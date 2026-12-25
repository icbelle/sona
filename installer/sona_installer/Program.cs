using System.Diagnostics;

namespace SonaInstaller;

internal static class Program
{
    private static readonly object LogLock = new();
    private static string? CustomLogFilePath;

    internal static string LogFilePath => Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "Sona", "Logs", "installer.log");

    private static string? NormalizeCustomLogPath(string raw)
    {
        var value = raw.Trim().Trim('"');
        if (string.IsNullOrWhiteSpace(value)) return null;
        try
        {
            return Path.GetFullPath(value);
        }
        catch (Exception error) when (error is ArgumentException or NotSupportedException or PathTooLongException)
        {
            return null;
        }
    }

    private static string? ParseCustomLogPath(string[] args)
    {
        for (var i = 0; i < args.Length; i++)
        {
            var arg = args[i];
            if (arg.StartsWith("/LOG=", StringComparison.OrdinalIgnoreCase))
            {
                var path = NormalizeCustomLogPath(arg["/LOG=".Length..]);
                if (path != null) return path;
            }
            else if (arg.StartsWith("--log=", StringComparison.OrdinalIgnoreCase))
            {
                var path = NormalizeCustomLogPath(arg["--log=".Length..]);
                if (path != null) return path;
            }
            else if ((arg.Equals("/LOG", StringComparison.OrdinalIgnoreCase) ||
                      arg.Equals("--log", StringComparison.OrdinalIgnoreCase)) &&
                     i + 1 < args.Length)
            {
                var path = NormalizeCustomLogPath(args[++i]);
                if (path != null) return path;
            }
        }
        return null;
    }

    [STAThread]
    private static int Main(string[] args)
    {
        CustomLogFilePath = ParseCustomLogPath(args);
        var options = new HashSet<string>(args, StringComparer.OrdinalIgnoreCase);
        var silent = options.Contains("--silent") ||
                     options.Contains("/S") ||
                     options.Contains("/SILENT") ||
                     options.Contains("/VERYSILENT");
        var isUpdateFlag = options.Contains("--update") || options.Contains("/SONAUPDATE=1");
        var closeApps = options.Contains("/CLOSEAPPLICATIONS") ||
                        options.Contains("--close-apps") ||
                        isUpdateFlag;
        var restartApps = options.Contains("/RESTARTAPPLICATIONS") || isUpdateFlag;
        var finishUninstall = args.Length == 2 && options.Contains("--finish-uninstall");

        LogInfo($"start version={InstallerEngine.Version} pid={Environment.ProcessId} silent={silent} update={isUpdateFlag}");

        try
        {
            if (finishUninstall)
            {
                LogInfo($"mode=finish-uninstall previousPid={args[1]}");
                InstallerEngine.FinishUninstall(int.Parse(args[1]));
                LogInfo("finish-uninstall complete");
                return 0;
            }

            ApplicationConfiguration.Initialize();
            if (options.Contains("--uninstall"))
            {
                LogInfo("mode=uninstall");
                InstallerEngine.StartUninstall();
            }
            else if (silent)
            {
                var location = InstallerEngine.FindInstallation();
                var shouldRelaunch = restartApps;
                LogInfo($"mode=silent dir=\"{location.Directory}\" existing={location.Existing} closeApps={closeApps} relaunch={shouldRelaunch}");
                InstallerEngine.Install(location.Directory, location.DesktopShortcut, closeApps, null);
                if (shouldRelaunch)
                {
                    InstallerEngine.Launch(location.Directory);
                }
                LogInfo("silent install complete");
            }
            else
            {
                var autoUpdate = options.Contains("--update");
                LogInfo($"mode={(autoUpdate ? "auto-update-ui" : "interactive-ui")}");
                using var window = new InstallerWindow(autoUpdate: autoUpdate);
                Application.Run(window);
                LogInfo("ui exited");
            }
            return 0;
        }
        catch (Exception error)
        {
            LogError(error, "fatal");
            if (!finishUninstall && !silent)
            {
                MessageBox.Show(
                    $"Sona could not update:\n\n{error.Message}\n\nLog: {LogFilePath}",
                    "Sona Setup",
                    MessageBoxButtons.OK,
                    MessageBoxIcon.Error);
            }
            return 1;
        }
    }

    internal static void LogInfo(string message)
    {
        WriteLogLine($"[{DateTimeOffset.Now:O}] [INFO] {message}");
    }

    internal static void LogError(Exception error, string? context = null)
    {
        var prefix = string.IsNullOrWhiteSpace(context) ? "[ERROR]" : $"[ERROR:{context}]";
        WriteLogLine($"[{DateTimeOffset.Now:O}] {prefix} {error.GetType().Name} code={error.HResult:X8}");
    }

    private static void WriteLogLine(string line)
    {
        lock (LogLock)
        {
            AppendLogFile(LogFilePath, line);
            if (!string.IsNullOrWhiteSpace(CustomLogFilePath) &&
                !StringComparer.OrdinalIgnoreCase.Equals(
                    Path.GetFullPath(CustomLogFilePath),
                    Path.GetFullPath(LogFilePath)))
            {
                AppendLogFile(CustomLogFilePath, line);
            }
        }
    }

    private static void AppendLogFile(string path, string line)
    {
        try
        {
            var dir = Path.GetDirectoryName(path);
            if (!string.IsNullOrEmpty(dir))
            {
                Directory.CreateDirectory(dir);
            }
            File.AppendAllText(path, line + Environment.NewLine);
        }
        catch (Exception logError) when (logError is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
        {
            Debug.WriteLine(logError);
        }
    }
}

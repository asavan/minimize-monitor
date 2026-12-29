Add-Type -AssemblyName System.Drawing

$customPng = Join-Path $PSScriptRoot "app_icon.png"
$customIco = Join-Path $PSScriptRoot "app_icon.ico"
$tempIco   = Join-Path $PSScriptRoot "temp_app_icon.ico"
$outputExe = Join-Path $PSScriptRoot "MinimizeMonitor.exe"

function Save-BitmapAsIco {
    param(
        [System.Drawing.Bitmap]$Bitmap,
        [string]$OutPath
    )

    $pngStream = New-Object System.IO.MemoryStream
    $Bitmap.Save($pngStream, [System.Drawing.Imaging.ImageFormat]::Png)
    $pngBytes = $pngStream.ToArray()

    $w = if ($Bitmap.Width -ge 256) { 0 } else { [byte]$Bitmap.Width }
    $h = if ($Bitmap.Height -ge 256) { 0 } else { [byte]$Bitmap.Height }

    $fs = [System.IO.File]::Create($OutPath)
    $bw = New-Object System.IO.BinaryWriter($fs)
    $bw.Write([uint16]0)
    $bw.Write([uint16]1)
    $bw.Write([uint16]1)
    $bw.Write([byte]$w)
    $bw.Write([byte]$h)
    $bw.Write([byte]0)
    $bw.Write([byte]0)
    $bw.Write([uint16]1)
    $bw.Write([uint16]32)
    $bw.Write([uint32]$pngBytes.Length)
    $bw.Write([uint32]22)
    $bw.Write($pngBytes)

    $bw.Close()
    $fs.Close()
    $pngStream.Dispose()
}

function Convert-PngToIco {
    param(
        [string]$PngPath,
        [string]$OutPath
    )

    $srcImg = [System.Drawing.Image]::FromFile($PngPath)
    try {
        $bmp = New-Object System.Drawing.Bitmap(32, 32)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        try {
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
            $g.Clear([System.Drawing.Color]::Transparent)
            $g.DrawImage($srcImg, 0, 0, 32, 32)

            Save-BitmapAsIco -Bitmap $bmp -OutPath $OutPath
        } finally {
            $g.Dispose()
            $bmp.Dispose()
        }
    } finally {
        $srcImg.Dispose()
    }
}

function New-DefaultMonitorIco {
    param([string]$OutPath)

    $bmp = New-Object System.Drawing.Bitmap(32, 32)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.Clear([System.Drawing.Color]::Transparent)

        $bgBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(0, 120, 215))
        $gp = New-Object System.Drawing.Drawing2D.GraphicsPath
        $r = 12
        $gp.AddArc(1, 1, $r, $r, 180, 90)
        $gp.AddArc(31 - $r, 1, $r, $r, 270, 90)
        $gp.AddArc(31 - $r, 31 - $r, $r, $r, 0, 90)
        $gp.AddArc(1, 31 - $r, $r, $r, 90, 90)
        $gp.CloseFigure()
        $g.FillPath($bgBrush, $gp)

        $whitePen = New-Object System.Drawing.Pen([System.Drawing.Color]::White, 2.2)
        $g.DrawRectangle($whitePen, 6, 6, 20, 14)
        $g.DrawLine($whitePen, 16, 20, 16, 25)
        $g.DrawLine($whitePen, 11, 25, 21, 25)

        $dashPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(140, 220, 255), 2.2)
        $g.DrawLine($dashPen, 10, 16, 22, 16)

        Save-BitmapAsIco -Bitmap $bmp -OutPath $OutPath

        $dashPen.Dispose()
        $whitePen.Dispose()
        $gp.Dispose()
        $bgBrush.Dispose()
    } finally {
        $g.Dispose()
        $bmp.Dispose()
    }
}

$sourceCode = @"
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace MinimizeActiveMonitor
{
    static class Program
    {
        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();

        [STAThread]
        static void Main()
        {
            SetProcessDPIAware();

            bool createdNew;
            using (Mutex mutex = new Mutex(true, "Global\\MinimizeActiveMonitorConfig", out createdNew))
            {
                if (!createdNew) return;

                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.Run(new TrayAppContext());
            }
        }
    }

    public class HotkeyConfig
    {
        public bool Ctrl { get; set; }
        public bool Alt { get; set; }
        public bool Shift { get; set; }
        public Keys Key { get; set; }
        public string DisplayText { get; set; }

        public static HotkeyConfig GetDefault()
        {
            return new HotkeyConfig
            {
                Ctrl = true,
                Alt = true,
                Shift = false,
                Key = Keys.M,
                DisplayText = "Ctrl+Alt+M"
            };
        }

        public static HotkeyConfig Load(string filePath)
        {
            if (!File.Exists(filePath))
            {
                return GetDefault();
            }

            try
            {
                string raw = File.ReadAllText(filePath).Trim();
                HotkeyConfig cfg = new HotkeyConfig();
                string[] parts = raw.Split(new[] { '+' }, StringSplitOptions.RemoveEmptyEntries);

                foreach (string p in parts)
                {
                    string token = p.Trim();
                    if (token.Equals("Ctrl", StringComparison.OrdinalIgnoreCase) || token.Equals("Control", StringComparison.OrdinalIgnoreCase))
                        cfg.Ctrl = true;
                    else if (token.Equals("Alt", StringComparison.OrdinalIgnoreCase))
                        cfg.Alt = true;
                    else if (token.Equals("Shift", StringComparison.OrdinalIgnoreCase))
                        cfg.Shift = true;
                    else
                    {
                        Keys parsedKey;
                        if (Enum.TryParse(token, true, out parsedKey))
                        {
                            cfg.Key = parsedKey;
                        }
                    }
                }

                if (cfg.Key == Keys.None)
                {
                    return GetDefault();
                }

                cfg.DisplayText = raw;
                return cfg;
            }
            catch
            {
                return GetDefault();
            }
        }
    }

    public class TrayAppContext : ApplicationContext
    {
        private NotifyIcon trayIcon;
        private Icon appIcon;
        private GlobalKeyboardHook keyboardHook;
        private HotkeyConfig config;
        private ToolStripMenuItem toggleItem;
        private string configPath;

        public TrayAppContext()
        {
            configPath = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "hotkey.txt");
            config = HotkeyConfig.Load(configPath);

            appIcon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);

            ContextMenuStrip menu = new ContextMenuStrip();

            toggleItem = new ToolStripMenuItem("Minimize / restore windows (" + config.DisplayText + ")");
            toggleItem.Click += (s, e) => WindowMinimizer.ToggleOnActiveMonitor();

            ToolStripMenuItem editConfigItem = new ToolStripMenuItem("Configure hotkey (hotkey.txt)");
            editConfigItem.Click += (s, e) =>
            {
                if (!File.Exists(configPath))
                {
                    File.WriteAllText(configPath, config.DisplayText);
                }
                Process.Start(new ProcessStartInfo(configPath) { UseShellExecute = true });
            };

            ToolStripMenuItem reloadConfigItem = new ToolStripMenuItem("Reload hotkey.txt");
            reloadConfigItem.Click += (s, e) => ReloadConfig();

            ToolStripMenuItem exitItem = new ToolStripMenuItem("Exit");
            exitItem.Click += (s, e) => ExitApp();

            menu.Items.Add(toggleItem);
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add(editConfigItem);
            menu.Items.Add(reloadConfigItem);
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add(exitItem);

            trayIcon = new NotifyIcon()
            {
                Icon = appIcon,
                ContextMenuStrip = menu,
                Text = "Minimize / restore windows (" + config.DisplayText + ")",
                Visible = true
            };

            trayIcon.DoubleClick += (s, e) => WindowMinimizer.ToggleOnActiveMonitor();

            keyboardHook = new GlobalKeyboardHook();
            keyboardHook.KeyPressed += OnGlobalKeyPressed;
            keyboardHook.Install();
        }

        private void ReloadConfig()
        {
            config = HotkeyConfig.Load(configPath);
            toggleItem.Text = "Minimize / restore windows (" + config.DisplayText + ")";
            trayIcon.Text = "Minimize / restore windows (" + config.DisplayText + ")";
        }

        private void OnGlobalKeyPressed(Keys key, bool ctrl, bool alt, bool shift)
        {
            if (ctrl == config.Ctrl && alt == config.Alt && shift == config.Shift && key == config.Key)
            {
                WindowMinimizer.ToggleOnActiveMonitor();
            }
        }

        private void ExitApp()
        {
            keyboardHook.Uninstall();
            trayIcon.Visible = false;
            trayIcon.Dispose();
            if (appIcon != null) appIcon.Dispose();
            Application.Exit();
        }
    }

    public class GlobalKeyboardHook
    {
        private delegate IntPtr LowLevelKeyboardProc(int nCode, IntPtr wParam, IntPtr lParam);

        [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
        private static extern IntPtr SetWindowsHookEx(int idHook, LowLevelKeyboardProc lpfn, IntPtr hMod, uint dwThreadId);

        [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
        private static extern bool UnhookWindowsHookEx(IntPtr hhk);

        [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
        private static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);

        [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
        private static extern IntPtr GetModuleHandle(string lpModuleName);

        [DllImport("user32.dll")]
        private static extern short GetAsyncKeyState(int vKey);

        private const int WH_KEYBOARD_LL = 13;
        private const int WM_KEYDOWN = 0x0100;
        private const int WM_SYSKEYDOWN = 0x0104;

        private LowLevelKeyboardProc _proc;
        private IntPtr _hookID = IntPtr.Zero;

        public event Action<Keys, bool, bool, bool> KeyPressed;

        public void Install()
        {
            _proc = HookCallback;
            using (Process curProcess = Process.GetCurrentProcess())
            using (ProcessModule curModule = curProcess.MainModule)
            {
                _hookID = SetWindowsHookEx(WH_KEYBOARD_LL, _proc, GetModuleHandle(curModule.ModuleName), 0);
            }
        }

        public void Uninstall()
        {
            if (_hookID != IntPtr.Zero)
            {
                UnhookWindowsHookEx(_hookID);
                _hookID = IntPtr.Zero;
            }
        }

        private IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam)
        {
            if (nCode >= 0 && (wParam == (IntPtr)WM_KEYDOWN || wParam == (IntPtr)WM_SYSKEYDOWN))
            {
                int vkCode = Marshal.ReadInt32(lParam);
                Keys key = (Keys)vkCode;

                bool ctrl = (GetAsyncKeyState((int)Keys.ControlKey) & 0x8000) != 0;
                bool alt = (GetAsyncKeyState((int)Keys.Menu) & 0x8000) != 0;
                bool shift = (GetAsyncKeyState((int)Keys.ShiftKey) & 0x8000) != 0;

                if (KeyPressed != null)
                {
                    KeyPressed(key, ctrl, alt, shift);
                }
            }
            return CallNextHookEx(_hookID, nCode, wParam, lParam);
        }
    }

    public static class WindowMinimizer
    {
        private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

        [DllImport("user32.dll")]
        private static extern bool EnumWindows(EnumWindowsProc enumProc, IntPtr lParam);

        [DllImport("user32.dll")]
        private static extern bool IsWindow(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern bool IsWindowVisible(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern bool IsIconic(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern int GetWindowTextLength(IntPtr hWnd);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern int GetClassName(IntPtr hWnd, System.Text.StringBuilder lpClassName, int nMaxCount);

        [DllImport("user32.dll", SetLastError = true)]
        private static extern int GetWindowLong(IntPtr hWnd, int nIndex);

        [DllImport("user32.dll")]
        private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

        [DllImport("user32.dll")]
        private static extern bool ShowWindowAsync(IntPtr hWnd, int nCmdShow);

        [DllImport("user32.dll")]
        private static extern IntPtr MonitorFromWindow(IntPtr hWnd, uint dwFlags);

        [DllImport("user32.dll")]
        private static extern IntPtr MonitorFromPoint(POINT pt, uint dwFlags);

        [DllImport("user32.dll")]
        private static extern bool GetCursorPos(out POINT lpPoint);

        [DllImport("user32.dll")]
        private static extern IntPtr GetForegroundWindow();

        [DllImport("user32.dll")]
        private static extern bool SetForegroundWindow(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern bool BringWindowToTop(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

        [DllImport("kernel32.dll")]
        private static extern uint GetCurrentThreadId();

        [DllImport("user32.dll")]
        private static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

        [DllImport("user32.dll")]
        private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

        [DllImport("user32.dll")]
        private static extern IntPtr GetShellWindow();

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern IntPtr FindWindow(string lpClassName, string lpWindowName);

        [DllImport("dwmapi.dll")]
        private static extern int DwmGetWindowAttribute(IntPtr hwnd, int dwAttribute, out int pvAttribute, int cbAttribute);

        [StructLayout(LayoutKind.Sequential)]
        private struct POINT
        {
            public int X;
            public int Y;
        }

        private const int SW_SHOWNOACTIVATE = 4;
        private const int SW_MINIMIZE = 6;
        private const int SW_RESTORE = 9;
        private const uint MONITOR_DEFAULTTONEAREST = 2;
        private const int DWMWA_CLOAKED = 14;
        private const int GWL_STYLE = -16;
        private const int GWL_EXSTYLE = -20;
        private const long WS_MINIMIZEBOX = 0x00020000L;
        private const long WS_EX_TOOLWINDOW = 0x00000080L;

        private static readonly IntPtr HWND_TOP = IntPtr.Zero;
        private const uint SWP_NOMOVE = 0x0002;
        private const uint SWP_NOSIZE = 0x0001;
        private const uint SWP_NOACTIVATE = 0x0010;

        private static readonly HashSet<string> IgnoredClasses = new HashSet<string>
        {
            "Progman",
            "WorkerW",
            "Shell_TrayWnd",
            "Shell_SecondaryTrayWnd",
            "NotifyIconOverflowWindow",
            "TopLevelWindowForOverflowXamlIsland",
            "Windows.UI.Core.CoreWindow",
            "XamlExplorerHostIslandWindow"
        };

        private static List<IntPtr> lastMinimizedWindows = new List<IntPtr>();
        private static IntPtr lastTopWindow = IntPtr.Zero;

        private static void ForceForegroundWindow(IntPtr targetHwnd)
        {
            if (targetHwnd == IntPtr.Zero || !IsWindow(targetHwnd)) return;

            IntPtr fgHwnd = GetForegroundWindow();
            uint dummyPid;
            uint currentThread = GetCurrentThreadId();
            uint fgThread = fgHwnd != IntPtr.Zero ? GetWindowThreadProcessId(fgHwnd, out dummyPid) : 0;
            uint targetThread = GetWindowThreadProcessId(targetHwnd, out dummyPid);

            bool attachedFg = false;
            bool attachedTarget = false;

            try
            {
                if (fgThread != 0 && fgThread != currentThread)
                    attachedFg = AttachThreadInput(currentThread, fgThread, true);
                if (targetThread != 0 && targetThread != currentThread && targetThread != fgThread)
                    attachedTarget = AttachThreadInput(currentThread, targetThread, true);

                BringWindowToTop(targetHwnd);
                SetForegroundWindow(targetHwnd);
            }
            finally
            {
                if (attachedTarget)
                    AttachThreadInput(currentThread, targetThread, false);
                if (attachedFg)
                    AttachThreadInput(currentThread, fgThread, false);
            }
        }

        private static IntPtr GetActiveMonitor()
        {
            IntPtr fg = GetForegroundWindow();
            if (fg != IntPtr.Zero && IsWindow(fg) && IsWindowVisible(fg) && !IsIconic(fg))
            {
                var sb = new System.Text.StringBuilder(256);
                GetClassName(fg, sb, sb.Capacity);
                string cls = sb.ToString();

                if (!IgnoredClasses.Contains(cls))
                {
                    return MonitorFromWindow(fg, MONITOR_DEFAULTTONEAREST);
                }
            }

            POINT pt;
            if (GetCursorPos(out pt))
            {
                return MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST);
            }

            return IntPtr.Zero;
        }

        public static void ToggleOnActiveMonitor()
        {
            IntPtr currentMonitor = GetActiveMonitor();
            if (currentMonitor == IntPtr.Zero) return;

            List<IntPtr> windowsToMinimize = GetMinimizableWindows(currentMonitor);

            if (windowsToMinimize.Count == 0 && lastMinimizedWindows.Count > 0)
            {
                bool anyRestored = false;

                // 1. Сначала разворачиваем все фоновые окна снизу вверх и выстраиваем их Z-order
                for (int i = lastMinimizedWindows.Count - 1; i >= 0; i--)
                {
                    IntPtr hWnd = lastMinimizedWindows[i];
                    if (hWnd == lastTopWindow) continue;

                    if (IsWindow(hWnd) && IsIconic(hWnd))
                    {
                        ShowWindow(hWnd, SW_SHOWNOACTIVATE);
                        SetWindowPos(hWnd, HWND_TOP, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
                        anyRestored = true;
                    }
                }

                // 2. Самым последним разворачиваем исходное активное окно и принудительно передаём ему фокус
                if (lastTopWindow != IntPtr.Zero && IsWindow(lastTopWindow))
                {
                    if (IsIconic(lastTopWindow))
                    {
                        ShowWindow(lastTopWindow, SW_RESTORE);
                        anyRestored = true;
                    }
                    ForceForegroundWindow(lastTopWindow);
                }

                lastMinimizedWindows.Clear();
                lastTopWindow = IntPtr.Zero;

                if (anyRestored) return;
            }

            lastMinimizedWindows.Clear();
            lastTopWindow = IntPtr.Zero;

            if (windowsToMinimize.Count > 0)
            {
                IntPtr fg = GetForegroundWindow();
                lastTopWindow = (fg != IntPtr.Zero && windowsToMinimize.Contains(fg))
                    ? fg
                    : windowsToMinimize[0];

                foreach (IntPtr hWnd in windowsToMinimize)
                {
                    ShowWindowAsync(hWnd, SW_MINIMIZE);
                    lastMinimizedWindows.Add(hWnd);
                }

                IntPtr desktopWnd = GetShellWindow();
                if (desktopWnd == IntPtr.Zero)
                {
                    desktopWnd = FindWindow("Progman", null);
                }
                if (desktopWnd != IntPtr.Zero)
                {
                    ForceForegroundWindow(desktopWnd);
                }
            }
        }

        private static List<IntPtr> GetMinimizableWindows(IntPtr targetMonitor)
        {
            List<IntPtr> result = new List<IntPtr>();
            var sb = new System.Text.StringBuilder(256);

            EnumWindows((hWnd, lParam) =>
            {
                if (!IsWindowVisible(hWnd) || IsIconic(hWnd)) return true;
                if (GetWindowTextLength(hWnd) == 0) return true;

                long exStyle = GetWindowLong(hWnd, GWL_EXSTYLE);
                if ((exStyle & WS_EX_TOOLWINDOW) != 0) return true;

                long style = GetWindowLong(hWnd, GWL_STYLE);
                if ((style & WS_MINIMIZEBOX) == 0) return true;

                int cloaked = 0;
                DwmGetWindowAttribute(hWnd, DWMWA_CLOAKED, out cloaked, 4);
                if (cloaked != 0) return true;

                sb.Clear();
                GetClassName(hWnd, sb, sb.Capacity);
                if (IgnoredClasses.Contains(sb.ToString())) return true;

                if (MonitorFromWindow(hWnd, MONITOR_DEFAULTTONEAREST) == targetMonitor)
                {
                    result.Add(hWnd);
                }
                return true;
            }, IntPtr.Zero);

            return result;
        }
    }
}
"@

if (Test-Path $outputExe) {
    try {
        Remove-Item $outputExe -Force -ErrorAction Stop
    } catch {
        Write-Host "Error: $outputExe is locked! Close the running app from the system tray (Exit) first." -ForegroundColor Red
        exit 1
    }
}

$iconToUse = $null
$iconSourceLabel = ""

try {
    if (Test-Path $customPng) {
        Convert-PngToIco -PngPath $customPng -OutPath $tempIco
        $iconToUse = $tempIco
        $iconSourceLabel = "custom PNG (app_icon.png)"
    } elseif (Test-Path $customIco) {
        $iconToUse = $customIco
        $iconSourceLabel = "custom ICO (app_icon.ico)"
    } else {
        New-DefaultMonitorIco -OutPath $tempIco
        $iconToUse = $tempIco
        $iconSourceLabel = "built-in generated icon"
    }

    $compilerParams = New-Object System.CodeDom.Compiler.CompilerParameters
    $compilerParams.GenerateExecutable = $true
    $compilerParams.OutputAssembly = $outputExe
    $compilerParams.CompilerOptions = "/target:winexe /optimize /win32icon:`"$iconToUse`""
    $compilerParams.ReferencedAssemblies.AddRange(@("System.dll", "System.Core.dll", "System.Drawing.dll", "System.Windows.Forms.dll"))

    $provider = New-Object Microsoft.CSharp.CSharpCodeProvider
    $results = $provider.CompileAssemblyFromSource($compilerParams, $sourceCode)

    if ($results.Errors.HasErrors) {
        Write-Host "Compilation error:" -ForegroundColor Red
        foreach ($err in $results.Errors) {
            Write-Host $err.ErrorText -ForegroundColor Yellow
        }
    } elseif (Test-Path $outputExe) {
        Write-Host "Success! Built $outputExe using $iconSourceLabel." -ForegroundColor Green
    }
} catch {
    Write-Host "Error:" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Yellow
} finally {
    if (Test-Path $tempIco) {
        Remove-Item $tempIco -Force -ErrorAction SilentlyContinue
    }
}

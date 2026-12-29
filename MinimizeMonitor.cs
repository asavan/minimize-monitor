using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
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
        public bool Win { get; set; }
        public Keys Key { get; set; }
        public string DisplayText { get; set; }

        public static HotkeyConfig GetDefault()
        {
            return new HotkeyConfig
            {
                Ctrl = true,
                Alt = true,
                Shift = false,
                Win = false,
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
                    else if (token.Equals("Win", StringComparison.OrdinalIgnoreCase) || token.Equals("Windows", StringComparison.OrdinalIgnoreCase))
                        cfg.Win = true;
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

        private bool OnGlobalKeyPressed(Keys key, bool ctrl, bool alt, bool shift, bool win)
        {
            if (ctrl == config.Ctrl && alt == config.Alt && shift == config.Shift && win == config.Win && key == config.Key)
            {
                WindowMinimizer.ToggleOnActiveMonitor();
                return win; // Подавляем системную обработку только если задействована клавиша Win
            }
            return false;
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

        public event Func<Keys, bool, bool, bool, bool, bool> KeyPressed;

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
                bool win = ((GetAsyncKeyState((int)Keys.LWin) & 0x8000) != 0) ||
                           ((GetAsyncKeyState((int)Keys.RWin) & 0x8000) != 0);

                if (KeyPressed != null && KeyPressed(key, ctrl, alt, shift, win))
                {
                    return (IntPtr)1;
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
        private static extern int GetClassName(IntPtr hWnd, StringBuilder lpClassName, int nMaxCount);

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
                var sb = new StringBuilder(256);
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
            var sb = new StringBuilder(256);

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

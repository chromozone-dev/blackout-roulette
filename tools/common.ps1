# Shared paths for the tools scripts. Dot-source it: . "$PSScriptRoot/common.ps1"
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path $PSScriptRoot -Parent
$ModName = 'BlackoutRoulette'
$SteamAppId = '2835570'
$GodotVersion = '4.1.1'
$GodotExe = Join-Path $RepoRoot ".tools/godot/Godot_v$GodotVersion-stable_win64_console.exe"
$UserDataDir = Join-Path $env:APPDATA 'Godot/app_userdata/Buckshot Roulette'
$ModLog = Join-Path $UserDataDir 'blackout_roulette.log'

. (Join-Path $RepoRoot 'packaging/game.ps1') # Get-SteamLibraries, Find-BuckshotDir, Stop-Game

# The game folder: local.json's gameDir, else BUCKSHOT_GAME_DIR or the Steam libraries.
function Find-GameDir {
    $local = Join-Path $RepoRoot 'local.json'
    if (Test-Path $local) {
        $cfg = Get-Content $local -Raw | ConvertFrom-Json
        if ($cfg.gameDir) { return $cfg.gameDir }
    }
    $dir = Find-BuckshotDir
    if ($dir) { return $dir }
    throw 'Could not find Buckshot Roulette. Set BUCKSHOT_GAME_DIR or create local.json with {"gameDir": "..."}.'
}

# For windows nobody needs to see: tests must not show up on the screen, or take the focus or the
# mouse, of whoever is at the computer. The program gets a Windows desktop of its own ("blackout-tests"),
# where it runs and draws as usual, out of sight. Returns its process.
function Start-Unseen([string]$Exe, [string]$Dir, [string[]]$Arguments) {
    if (-not ('BlackoutTests.Unseen' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;
namespace BlackoutTests {
    public static class Unseen {
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct StartupInfo {
            public int cb; public string reserved, desktop, title;
            public int x, y, xSize, ySize, xChars, yChars, fill, flags;
            public short show, reserved2; public IntPtr reserved3, input, output, error;
        }
        [StructLayout(LayoutKind.Sequential)]
        struct ProcessInfo { public IntPtr process, thread; public int processId, threadId; }
        [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern IntPtr CreateDesktopW(string name, IntPtr device, IntPtr mode, int flags, uint access, IntPtr security);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern bool CreateProcessW(string app, StringBuilder line, IntPtr a, IntPtr b, bool inherit, uint flags,
            IntPtr env, string dir, ref StartupInfo start, out ProcessInfo info);
        [DllImport("kernel32.dll")]
        static extern bool CloseHandle(IntPtr h);
        public static int Start(string exe, string line, string dir) {
            const string name = "blackout-tests";
            if (CreateDesktopW(name, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero) == IntPtr.Zero) throw new Win32Exception();
            var start = new StartupInfo { desktop = name };
            start.cb = Marshal.SizeOf(start);
            ProcessInfo info;
            if (!CreateProcessW(exe, new StringBuilder(line), IntPtr.Zero, IntPtr.Zero, false, 0x08000000, IntPtr.Zero, dir, ref start, out info))
                throw new Win32Exception();
            CloseHandle(info.thread);
            CloseHandle(info.process);
            return info.processId;
        }
    }
}
'@
    }
    $line = (@($Exe) + $Arguments | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }) -join ' '
    Get-Process -Id ([BlackoutTests.Unseen]::Start($Exe, $line, $Dir))
}

# Compares CPU work marked as "background" (EcoQoS) with the same work at full speed.
# Changes nothing on the system. Takes about 40 seconds.
$ErrorActionPreference = 'Stop'

if (-not ('Win11FixesBench' -as [type])) {
    Add-Type @'
using System; using System.Diagnostics; using System.Runtime.InteropServices; using System.Threading;
public class Win11FixesBench {
    [StructLayout(LayoutKind.Sequential)] struct State { public uint Version, ControlMask, StateMask; }
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool SetProcessInformation(IntPtr h, int cls, ref State s, uint size);
    [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();

    // (1,1) = throttled, (1,0) = never throttled, (0,0) = let Windows decide
    public static void Set(uint control, uint state) {
        State s; s.Version = 1; s.ControlMask = control; s.StateMask = state;
        if (!SetProcessInformation(GetCurrentProcess(), 4, ref s, 12)) throw new System.ComponentModel.Win32Exception();
    }

    public static long Run(int threads) {
        long total = 0; var pool = new Thread[threads];
        for (int i = 0; i < threads; i++) {
            pool[i] = new Thread(() => {
                long n = 0; double x = 1.1; var w = Stopwatch.StartNew();
                while (w.ElapsedMilliseconds < 3000) { for (int k = 0; k < 100000; k++) x = Math.Sqrt(x * 1.7 + k); n++; }
                if (x < 0) n = 0;
                Interlocked.Add(ref total, n);
            });
            pool[i].Start();
        }
        foreach (var t in pool) t.Join();
        return total;
    }
}
'@
}

try {
    foreach ($round in 1..2) {
        foreach ($threads in 1, 4, [Environment]::ProcessorCount) {
            [Win11FixesBench]::Set(1, 1); $background = [Win11FixesBench]::Run($threads)
            [Win11FixesBench]::Set(1, 0); $full = [Win11FixesBench]::Run($threads)
            '{0,2} threads: background work runs at {1:P0} of full speed' -f $threads, ($background / $full)
        }
    }
} finally {
    [Win11FixesBench]::Set(0, 0)
}

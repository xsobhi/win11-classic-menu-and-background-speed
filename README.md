# Windows 11: classic right-click menu and full-speed background apps

Two fixes for Windows 11:

- **Full right-click menu.** Brings back the Windows 10 style menu, so 7-Zip and everything else shows up without "Show more options".
- **Slow unfocused windows on Intel hybrid CPUs.** Stops background work, such as renders and installs, from being limited to the small E-cores.

## Use

Plug in your laptop, open PowerShell in this folder and run:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\fix.ps1
```

Accept the admin prompt if one appears, then restart the PC.

```powershell
.\fix.ps1 -Status       # show the current state, change nothing
.\fix.ps1 -Undo         # go back to Windows defaults
.\fix.ps1 -Only Menu    # only some parts: Menu, PowerMode, Throttling
.\benchmark.ps1         # measure background speed against full speed
```

## What it changes

| Part | Change | Admin |
|---|---|---|
| `Menu` | Adds an empty `InprocServer32` under `HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}` | No |
| `PowerMode` | Sets the plugged-in power mode to Best performance | No |
| `Throttling` | Sets `PowerThrottlingOff` to 1 under `HKLM\SYSTEM\CurrentControlSet\Control\Power\PowerThrottling` | Yes |

`-Undo` sets the power mode to Balanced, whatever it was before.

## Results

Measured on one laptop with an i7-13620H (6 P-cores, 4 E-cores), plugged in. `Throttling` was already on in both columns, so the difference comes from `PowerMode`.

| Background work | Balanced | Best performance |
|---|---|---|
| 4 threads | 54-60% of full speed | 99% |
| 16 threads | 20% | 101-102% |
| Share done on P-cores | 0% | 78-93% |

`Throttling` was not enough by itself, and its separate effect was not isolated.

## Good to know

- Expect more heat and fan noise under load.
- Battery mode is left alone, so background work can still be slow when unplugged.
- Laptop vendor software may change the power mode back. Check **Settings > System > Power & battery**.
- The menu change relies on an undocumented registry key, and the power mode on an undocumented Windows call. A Windows update could break either.

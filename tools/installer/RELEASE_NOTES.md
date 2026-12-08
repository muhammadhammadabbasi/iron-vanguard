## Download - choose ONE option

**Option A - one file (fast internet):** download `IronVanguard_Setup_vX.Y.Z.exe` and run it.

**Option B - small parts (if the big download keeps breaking):**
1. Download `IronVanguard_Setup_vX.Y.Z_Parts.exe` **and every** `IronVanguard_vX.Y.Z_data.00N` file (about 90 MB each).
2. Keep them all in the **same folder** (for example Downloads).
3. Run `IronVanguard_Setup_vX.Y.Z_Parts.exe`. It checks every part first; if one part is broken it tells you which one, so you only download that part again.

If Windows SmartScreen appears: **More info -> Run anyway**.

**Check a file (optional):** in PowerShell run `Get-FileHash .\FILENAME` and compare with `SHA256SUMS.txt`.

Both installers were installed and checked automatically on a Windows emulator (Wine) before this release was published.

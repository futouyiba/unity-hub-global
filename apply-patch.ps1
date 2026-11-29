$p = 'C:\Program Files\Unity Hub\resources\app.asar'
$backup = "$p.intl-backup"
Copy-Item -LiteralPath $backup -Destination $p -Force
$enc = [System.Text.Encoding]::GetEncoding(28591)  # Latin-1, byte<->char lossless
$bytes = [System.IO.File]::ReadAllBytes($p)
$s = $enc.GetString($bytes)
$old = 'https://public-cdn.cloud.unity3d.com/config/'
$new = 'https://public-cdn.cloud.unity3d.com/confx4/'  # SAME LENGTH as old
if ($old.Length -ne $new.Length) { throw 'length mismatch!' }
$count = ([regex]::Matches($s, [regex]::Escape($old))).Count
$s = $s.Replace($old, $new)
[System.IO.File]::WriteAllBytes($p, $enc.GetBytes($s))
Write-Output "restored from backup, replaced $count occurrences (same length)"

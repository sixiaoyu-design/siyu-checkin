$ErrorActionPreference = 'Stop'
$dst = 'D:\apkbuild\siyu'
$bt  = 'D:\AndroidDev\sdk\build-tools\35.0.0'
$jar = 'D:\AndroidDev\sdk\platforms\android-34\android.jar'
$py  = 'D:\AndroidDev'
$step = 0
function Step($msg) { $script:step++; Write-Host "[$script:step] $msg" }

Remove-Item "$dst\build" -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path "$dst\build\gen","$dst\build\classes","$dst\build\dex" | Out-Null

Step 'copy html'
Copy-Item -LiteralPath 'E:\个人文档\app\HTML\思屿打卡\index.html' -Destination "$dst\app\src\main\assets\index.html" -Force

Step 'aapt2 compile'
& "$bt\aapt2.exe" compile --dir "$dst\app\src\main\res" -o "$dst\build\res.zip"
if ($LASTEXITCODE -ne 0) { throw 'aapt2 compile failed' }

Step 'aapt2 link'
& "$bt\aapt2.exe" link -o "$dst\build\base.apk" --manifest "$dst\app\src\main\AndroidManifest.xml" -I $jar -A "$dst\app\src\main\assets" --java "$dst\build\gen" "$dst\build\res.zip"
if ($LASTEXITCODE -ne 0) { throw 'aapt2 link failed' }

Step 'javac'
$files = @()
$files += (Get-ChildItem "$dst\build\gen" -Recurse -Filter *.java).FullName
$files += (Get-ChildItem "$dst\app\src\main\java" -Recurse -Filter *.java).FullName
& javac -source 8 -target 8 -bootclasspath $jar -encoding UTF-8 -d "$dst\build\classes" $files 2>$null
if ($LASTEXITCODE -ne 0) { throw 'javac failed' }

Step 'd8'
$cls = (Get-ChildItem "$dst\build\classes" -Recurse -Filter *.class).FullName
& "$bt\d8.bat" --release --lib $jar --min-api 23 --output "$dst\build\dex" $cls
if ($LASTEXITCODE -ne 0) { throw 'd8 failed' }

Step 'add dex'
$zip = [System.IO.Compression.ZipFile]::Open("$dst\build\base.apk", 'Update')
$e = $zip.GetEntry('classes.dex')
if ($e) { $zip.DeleteEntry('classes.dex') }
[System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, "$dst\build\dex\classes.dex", 'classes.dex', [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
$zip.Dispose()

Step 'zipalign'
& "$bt\zipalign.exe" -f -p 4 "$dst\build\base.apk" "$dst\build\aligned.apk"
if ($LASTEXITCODE -ne 0) { throw 'zipalign failed' }

Step 'sign'
& "$bt\apksigner.bat" sign --ks "$dst\debug.keystore" --ks-pass pass:android --key-pass pass:android --ks-key-alias androiddebugkey --v1-signing-enabled true --v2-signing-enabled true --out "$dst\build\out.apk" "$dst\build\aligned.apk"
if ($LASTEXITCODE -ne 0) { throw 'sign failed' }

Step 'done'
Get-Item "$dst\build\out.apk" | Select-Object FullName, Length

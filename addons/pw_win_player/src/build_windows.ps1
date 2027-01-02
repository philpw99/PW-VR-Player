$ErrorActionPreference = "Stop"
$srcDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$binDir = Join-Path (Split-Path -Parent $srcDir) "bin"
New-Item -ItemType Directory -Force -Path $binDir | Out-Null

$outDll = Join-Path $binDir "pw_win_player.windows.x86_64.dll"
$srcCpp = Join-Path $srcDir "pw_win_player.cpp"

& g++ -std=c++17 -O2 -shared `
    -D_WIN32_WINNT=0x0A00 `
    -I "$srcDir" `
    -I "$srcDir\include" `
    -static-libgcc -static-libstdc++ -static `
    "$srcCpp" `
    -o "$outDll" `
    -lopengl32 -lgdi32 -luser32 -lole32 -lshell32 -luuid -lwindowscodecs -ld3d11 -ldcomp -lruntimeobject -lpthread
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Get-Item $outDll | Select-Object Name, Length, LastWriteTime

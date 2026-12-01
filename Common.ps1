#    This file is part of GetUru.
#
#    GetUru is free software: you can redistribute it and/or modify
#    it under the terms of the GNU General Public License as published by
#    the Free Software Foundation, either version 3 of the License, or
#    (at your option) any later version.
#
#    GetUru is distributed in the hope that it will be useful,
#    but WITHOUT ANY WARRANTY; without even the implied warranty of
#    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#    GNU General Public License for more details.
#
#    You should have received a copy of the GNU General Public License
#    along with GetUru.  If not, see <http://www.gnu.org/licenses/>.

$DownloadDir = "$InstallDir/downloads"
$AssetsDir = "$InstallDir/downloads/moul-assets"
$ClientDir = "$InstallDir/client"
$ClientShortcutPath = "$InstallDir/Start Uru.lnk"

$GitDownloadURL = "https://github.com/git-for-windows/git/releases/download/v2.45.2.windows.1/MinGit-2.45.2-busybox-32-bit.zip"
$GitDownloadFilename = "MinGit-2.45.2-busybox-32-bit.zip"
$GitHash = "9e8ede5629d928f943909f0f3225b27716bdaa95018a3c6cf6276fbc99ee19da"
$GitPath = "cmd/git.exe"

$GitLfsDownloadURL = "https://github.com/git-lfs/git-lfs/releases/download/v3.5.1/git-lfs-windows-386-v3.5.1.zip"
$GitLfsDownloadFilename = "git-lfs-windows-386-v3.5.1.zip"
$GitLfsHash = "ea5138789c4f19ed71d30c3e407f43bd270771028d37e5292378a8ea2c154377"
$GitLfsPath = "git-lfs-3.5.1/git-lfs.exe"

$Client32DownloadURL = "https://github.com/H-uru/Plasma/releases/download/last-successful/plasma-windows-x86-internal-release.zip"
$Client32DownloadFilename = "plasma-windows-x86-internal-release.zip"
$Client64DownloadURL = "https://github.com/H-uru/Plasma/releases/download/last-successful/plasma-windows-x64-internal-release.zip"
$Client64DownloadFilename = "plasma-windows-x64-internal-release.zip"

$AssetsRevFile = "$DownloadDir/moul-assets.rev"

function Install-Program($cmd, $forcedl, $name, $url, $filename, $hash, $cmdpath) {
    Write-Host -ForegroundColor Cyan "Checking for $name..."
    if (!$forcedl) {
        try {
            $maybecmd = Get-Command $cmd
            Write-Host -ForegroundColor Green "... found $($maybecmd.Path)"
            return $maybecmd.Path
        } catch {
            # No worries, we'll handle not finding the command later.
        }
    }

    try {
        Push-Location $DownloadDir

        if (Test-Path $filename -PathType Leaf) {
            Write-Host -ForegroundColor Yellow "... already downloaded $filename"
        } else {
            Write-Host -ForegroundColor Cyan "... downloading $name"
            if ($PSVersionTable.PSVersion.Major -ge 3) {
                Invoke-WebRequest $url -OutFile $filename | Write-Output
            } else {
                $client = New-Object System.Net.WebClient
                $client.DownloadFile($url, $filename)
            }
            $filehash = $(Get-FileHash $filename).Hash
            if ($filehash -ne $hash) {
                Remove-Item $filename
                throw "Hash validation failure for $filename$newline`Expected: $hash$newline`Actual: $filehash";
            }
        }

        $zipname = (Get-Item $filename).BaseName
        $progpath = "$zipname/$cmdpath"
        if (Test-Path $progpath -PathType Leaf) {
            Write-Host -ForegroundColor Green "... found $progpath"
            return "$(Get-Location)/$progpath"
        } elseif (Test-Path $zipname -PathType Container) {
            Write-Host -ForegroundColor Yellow "... already extracted $zipname but the program is missing? Deleting..."
            Remove-Item $zipname -Recurse
        }

        Expand-Archive -Path $filename -DestinationPath $zipname | Write-Output
        return "$(Get-Location)/$progpath"
    } finally {
        Pop-Location
    }
}

function New-JunctionSafe($link, $source) {
    Write-Host -ForegroundColor Cyan "Checking junction $link..."

    $item = Get-Item -Path $link -Force -ErrorAction SilentlyContinue
    if ($item) {
        if ($item.LinkType -eq "Junction") {
            # Re-create the link in case it's stale.
            $item.Delete()
            New-Item -ItemType Junction -Path $link -Target $source | Out-Null
            return
        }

        # Real directory left over from an older install, move it aside.
        $backup = "$link.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        Write-Host -ForegroundColor Yellow "... $link is not a junction, moving to $backup"
        Move-Item -Path $link -Destination $backup

        # Point out files the user added that the asset repo doesn't have.
        $backupPath = Resolve-Path $backup
        $extras = Get-ChildItem -Path $backup -Recurse -File -Force | Where-Object {
            $rel = $_.FullName.Substring($backupPath.Path.Length)
            !(Test-Path -LiteralPath (Join-Path $source $rel))
        }
        if ($extras) {
            Write-Host -ForegroundColor Yellow "... $($extras.Count) file(s) in $backup are not part of the game assets:"
            $extras | ForEach-Object { Write-Host -ForegroundColor Yellow "      $($_.FullName.Substring($backupPath.Path.Length + 1))" }
            Write-Host -ForegroundColor Yellow "... copy any you still need into $link"
        } else {
            Write-Host -ForegroundColor Green "... $backup has the same content as $link, removing $backup"
            Remove-Item -Path $backup -Force -Recurse
        }
    }

    New-Item -ItemType Junction -Path $link -Target $source | Out-Null
}

function New-Shortcut($Path, $Target, $Arguments) {
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($Path)
    $shortcut.TargetPath = $Target
    $shortcut.Arguments = $Arguments
    $shortcut.WorkingDirectory = $(Get-Item $Target).Directory.FullName
    $shortcut.Save()
}


[CmdletBinding()]
param(
    [string]$WindowsBuild,
    [string]$AndroidApk,
    [string]$WixBin
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$versionLine = Select-String -LiteralPath (Join-Path $project 'pubspec.yaml') -Pattern '^version:\s*(\d+\.\d+\.\d+)\+\d+\s*$'
if (-not $versionLine) {
    throw 'Не удалось прочитать номер версии из pubspec.yaml.'
}
$version = $versionLine.Matches[0].Groups[1].Value
if (-not $WindowsBuild) {
    $WindowsBuild = Join-Path $project 'build\windows\x64\runner\Release'
}
if (-not $AndroidApk) {
    $AndroidApk = Join-Path $project 'build\app\outputs\flutter-apk\app-debug.apk'
}
$appRoot = (Resolve-Path -LiteralPath $WindowsBuild).Path
$apk = (Resolve-Path -LiteralPath $AndroidApk).Path
$launcher = Join-Path $appRoot 'kotpodrukoy.exe'
if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) {
    throw "В сборке отсутствует $launcher"
}

$output = Join-Path $project 'dist'
New-Item -Path $output -ItemType Directory -Force | Out-Null
$androidAsset = Join-Path $output "kot-pod-rukoy-$version-android-test.apk"
$portable = Join-Path $output "kot-pod-rukoy-$version-windows-x64.zip"
Copy-Item -LiteralPath $apk -Destination $androidAsset
Compress-Archive -Path (Join-Path $appRoot '*') -DestinationPath $portable -Force

function Add-WixElement {
    param([System.Xml.XmlElement]$Parent, [string]$Kind, [hashtable]$Attributes)
    $element = $Parent.OwnerDocument.CreateElement($Kind, $Parent.NamespaceURI)
    foreach ($attribute in $Attributes.GetEnumerator()) {
        $element.SetAttribute([string]$attribute.Key, [string]$attribute.Value)
    }
    [void]$Parent.AppendChild($element)
    return ,$element
}

function Get-PathId([string]$Path) {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Path.ToLowerInvariant())
    return [Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($bytes)).Substring(0, 20)
}

function New-Installer {
    $wix = (Resolve-Path -LiteralPath $WixBin).Path
    $candle = Join-Path $wix 'candle.exe'
    $light = Join-Path $wix 'light.exe'
    $working = Join-Path $project 'build\installer'
    New-Item -Path $working -ItemType Directory -Force | Out-Null
    [xml]$definition = @'
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
    <Product Id="*" Name="Кот под рукой" Language="1049" Codepage="1251"
        Version="0.0.0" Manufacturer="DIXON STUDIO"
        UpgradeCode="75ADFC28-62A6-48B2-95F4-CF24636E81DE">
        <Package InstallerVersion="500" Compressed="yes" InstallScope="perUser" />
        <MajorUpgrade DowngradeErrorMessage="Уже установлена более новая версия." />
        <MediaTemplate EmbedCab="yes" />
        <Property Id="ARPPRODUCTICON" Value="KotIcon" />
        <Directory Id="TARGETDIR" Name="SourceDir">
            <Directory Id="LocalAppDataFolder">
                <Directory Id="INSTALLFOLDER" Name="Kot Pod Rukoy" />
            </Directory>
            <Directory Id="ProgramMenuFolder">
                <Directory Id="MenuFolder" Name="DIXON STUDIO">
                    <Component Id="AppShortcut" Guid="*">
                        <Shortcut Id="RunKot" Name="Кот под рукой"
                            Target="[INSTALLFOLDER]kotpodrukoy.exe"
                            WorkingDirectory="INSTALLFOLDER" Icon="KotIcon" />
                        <RemoveFolder Id="RemoveMenuFolder" On="uninstall" />
                        <RegistryValue Root="HKCU" Key="Software\DIXON STUDIO\KotPodRukoy\Installer"
                            Name="StartMenu" Type="integer" Value="1" KeyPath="yes" />
                    </Component>
                </Directory>
            </Directory>
        </Directory>
        <Feature Id="Application" Title="Кот под рукой" Level="1">
            <ComponentRef Id="AppShortcut" />
        </Feature>
    </Product>
</Wix>
'@
    $namespace = [System.Xml.XmlNamespaceManager]::new($definition.NameTable)
    $namespace.AddNamespace('w', $definition.DocumentElement.NamespaceURI)
    $product = $definition.SelectSingleNode('//w:Product', $namespace)
    $product.SetAttribute('Version', $version)
    $feature = $definition.SelectSingleNode('//w:Feature', $namespace)
    $root = $definition.SelectSingleNode("//w:Directory[@Id='INSTALLFOLDER']", $namespace)
    $icon = Join-Path $project 'windows\runner\resources\app_icon.ico'
    $null = Add-WixElement $product 'Icon' @{Id='KotIcon'; SourceFile=$icon}
    $directories = @{'.'=$root}
    $keys = 'Software\DIXON STUDIO\KotPodRukoy\Installer'
    foreach ($folder in Get-ChildItem -LiteralPath $appRoot -Directory -Recurse | Sort-Object { $_.FullName.Length }) {
        $relative = [System.IO.Path]::GetRelativePath($appRoot, $folder.FullName)
        $parent = [System.IO.Path]::GetRelativePath($appRoot, $folder.Parent.FullName)
        $id = Get-PathId $relative
        $directories[$relative] = Add-WixElement $directories[$parent] 'Directory' @{
            Id="Dir_$id"; Name=$folder.Name
        }
    }
    foreach ($path in $directories.Keys | Sort-Object) {
        $id = Get-PathId $path
        $component = Add-WixElement $directories[$path] 'Component' @{Id="Clean_$id"; Guid='*'}
        $null = Add-WixElement $component 'RemoveFolder' @{Id="Remove_$id"; On='uninstall'}
        $null = Add-WixElement $component 'RegistryValue' @{
            Root='HKCU'; Key=$keys; Name="Directory_$id"; Type='integer'; Value='1'; KeyPath='yes'
        }
        $null = Add-WixElement $feature 'ComponentRef' @{Id="Clean_$id"}
    }
    foreach ($file in Get-ChildItem -LiteralPath $appRoot -File -Recurse | Sort-Object FullName) {
        $path = [System.IO.Path]::GetRelativePath($appRoot, $file.FullName)
        $parent = [System.IO.Path]::GetRelativePath($appRoot, $file.DirectoryName)
        $id = Get-PathId $path
        $identity = [System.Text.Encoding]::UTF8.GetBytes("studio.dixon.kotpodrukoy/installer/$($path.ToLowerInvariant())")
        $digest = [Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData($identity))
        $fileGuid = [Guid]::ParseExact($digest.Substring(0, 32), 'N').ToString()
        $component = Add-WixElement $directories[$parent] 'Component' @{Id="Item_$id"; Guid=$fileGuid}
        $null = Add-WixElement $component 'File' @{
            Id="File_$id"; Name=$file.Name; Source=$file.FullName; KeyPath='no'
        }
        $null = Add-WixElement $component 'RegistryValue' @{
            Root='HKCU'; Key=$keys; Name="File_$id"; Type='integer'; Value='1'; KeyPath='yes'
        }
        $null = Add-WixElement $feature 'ComponentRef' @{Id="Item_$id"}
    }

    $source = Join-Path $working 'Kot.wxs'
    $object = Join-Path $working 'Kot.wixobj'
    $installer = Join-Path $output "kot-pod-rukoy-$version-windows-x64.msi"
    $definition.Save($source)
    & $candle -nologo -arch x64 -out $object $source | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'WiX не скомпилировал описание установщика.' }
    & $light -nologo -out $installer $object | Out-Host
    if ($LASTEXITCODE -ne 0) { throw 'WiX не собрал MSI.' }
    return $installer
}

$assets = @($androidAsset, $portable)
if ($WixBin) {
    $assets += New-Installer
}
$checksums = foreach ($file in $assets) {
    '{0}  {1}' -f (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant(), (Split-Path -Leaf $file)
}
Set-Content -LiteralPath (Join-Path $output 'SHA256SUMS.txt') -Value $checksums -Encoding ascii
Get-Item -LiteralPath $assets | Select-Object Name,Length

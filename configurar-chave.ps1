# Execute no Windows com a conta usada para gerar o APK original.
$ErrorActionPreference = 'Stop'
$repo = 'AlbertBidjeke/minha-programacao'
$esperado = 'd4d7a5c014c3b8c201ad3b95df03d06cd2ed265f361648071ecaaddaa23930ef'
$arquivo = Join-Path $env:USERPROFILE '.android\debug.keystore'
if (!(Test-Path -LiteralPath $arquivo -PathType Leaf)) { throw "Chave ausente em $arquivo. Nao crie outra." }
$tool = Get-Command keytool.exe -ErrorAction SilentlyContinue
if ($tool) { $keytool = $tool.Source }
else { $keytool = Join-Path $env:ProgramFiles 'Android\Android Studio\jbr\bin\keytool.exe' }
if (!(Test-Path -LiteralPath $keytool)) { throw 'Instale o JDK ou coloque keytool.exe no PATH.' }
$cert = & $keytool -exportcert -rfc -keystore $arquivo -alias androiddebugkey -storepass android
if ($LASTEXITCODE -ne 0) { throw 'Nao consegui ler o certificado original.' }
$base64 = ($cert -join '') -replace '-----BEGIN CERTIFICATE-----|-----END CERTIFICATE-----',''
$sha = [Security.Cryptography.SHA256]::Create()
try { $hash = [BitConverter]::ToString($sha.ComputeHash([Convert]::FromBase64String($base64))).Replace('-','') }
finally { $sha.Dispose() }
if ($hash -ne $esperado) { throw 'A chave difere da usada no APK original. Nada foi enviado.' }
if (!(Get-Command gh.exe -ErrorAction SilentlyContinue)) { throw 'Instale o GitHub CLI com winget install --id GitHub.cli e reabra o PowerShell.' }
gh auth status --hostname github.com
if ($LASTEXITCODE -ne 0) { throw 'Execute gh auth login --hostname github.com --web e tente novamente.' }
Write-Host "Assinatura confirmada. Destino: $repo / ANDROID_KEYSTORE_BASE64"
if ((Read-Host 'Criar ou substituir esse segredo do GitHub Actions? Digite SIM') -ne 'SIM') { return }
[Convert]::ToBase64String([IO.File]::ReadAllBytes($arquivo)) | gh secret set ANDROID_KEYSTORE_BASE64 --repo $repo --app actions
if ($LASTEXITCODE -ne 0) { throw 'Falha ao salvar o segredo. Verifique o acesso ao repositorio.' }
Write-Host 'Segredo salvo no GitHub Actions.' -ForegroundColor Green

# Publica uma nova versão do app "Programação" no GitHub.
# O app no celular dela encontra a versão nova sozinho e oferece o botão "Atualizar agora".
#
# Uso:   .\publicar.ps1 "O que mudou nesta versão"
#        .\publicar.ps1 "Texto" -Versao 2.0.0     (para escolher o número; sem isso, sobe 1 no último número)

param(
    [Parameter(Mandatory = $true)][string]$Novidades,
    [string]$Versao
)
$ErrorActionPreference = 'Stop'
$app = Join-Path $PSScriptRoot 'app'

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
    throw 'Falta o GitHub CLI. Instale com:  winget install --id GitHub.cli   e depois rode:  gh auth login'
}

# Repositório: o mesmo que está no app (lib/update.dart)
$repo = (Select-String -Path (Join-Path $app 'lib\update.dart') -Pattern "updateRepo = '([^']+)'").Matches[0].Groups[1].Value
if ($repo -like 'USUARIO/*') { throw 'Configure o repositório em app\lib\update.dart antes de publicar.' }

# Número da versão (pubspec.yaml): sobe sozinho, para nunca esquecer
$pubspec = Join-Path $app 'pubspec.yaml'
$m = (Select-String -Path $pubspec -Pattern '^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)').Matches[0].Groups
$build = [int]$m[4].Value + 1
if (-not $Versao) { $Versao = "$($m[1].Value).$($m[2].Value).$([int]$m[3].Value + 1)" }
$linhas = (Get-Content $pubspec -Encoding utf8) -replace '^version:.*', "version: $Versao+$build"
[IO.File]::WriteAllLines($pubspec, $linhas, (New-Object Text.UTF8Encoding $false))  # sem BOM: o Flutter exige
Write-Host "Versão $Versao (build $build)" -ForegroundColor Yellow

# Gera os APKs (sempre neste computador: a assinatura precisa ser a mesma)
Push-Location $app
try { flutter build apk --release --split-per-abi; if ($LASTEXITCODE) { throw 'O build falhou.' } }
finally { Pop-Location }

$out = Join-Path $app 'build\app\outputs\flutter-apk'
Copy-Item (Join-Path $out 'app-arm64-v8a-release.apk') (Join-Path $out 'Programacao-arm64.apk') -Force
Copy-Item (Join-Path $out 'app-armeabi-v7a-release.apk') (Join-Path $out 'Programacao-armv7.apk') -Force
Copy-Item (Join-Path $out 'Programacao-arm64.apk') (Join-Path $PSScriptRoot 'Programacao.apk') -Force

# Guarda o código e publica a versão
# (o git escreve avisos inofensivos na saída de erro; não devem parar o script)
$ErrorActionPreference = 'Continue'
Push-Location $PSScriptRoot
try {
    git add -A
    git commit -m "Versão ${Versao}: $Novidades" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" | Out-Null
    git push
    gh release create "v$Versao" (Join-Path $out 'Programacao-arm64.apk') (Join-Path $out 'Programacao-armv7.apk') `
        --repo $repo --title "Versão $Versao" --notes $Novidades
    if ($LASTEXITCODE) { throw 'Não consegui publicar no GitHub.' }
}
finally { Pop-Location }

Write-Host "Publicado! O app vai oferecer a versão $Versao na próxima vez que for aberto." -ForegroundColor Green

# 開発用 PowerShell 関数のローダー。
# Functions/*.ps1 をドットソースするだけ。1関数=1ファイルで追加する。
$functionFiles = Get-ChildItem -Path (Join-Path $PSScriptRoot 'Functions' '*.ps1') -ErrorAction SilentlyContinue
foreach ($file in $functionFiles) {
    . $file.FullName
}

# 旧バージョンは fzf の IME 対策として FZF_DEFAULT_OPTS に
# enter:transform / ctrl-o:accept を追加していた。
# --height を使わない全画面 fzf では不要で、残っていると Enter が
# 1 回余分に必要になるため、読み込み時に取り除く。
if ($env:FZF_DEFAULT_OPTS -and $env:FZF_DEFAULT_OPTS -match 'fzf-ime-enter\.sh') {
    $env:FZF_DEFAULT_OPTS = $env:FZF_DEFAULT_OPTS -replace "--bind\s+'enter:transform:sh\s+""[^""]*fzf-ime-enter\.sh""'\s*", ''
    $env:FZF_DEFAULT_OPTS = $env:FZF_DEFAULT_OPTS -replace "--bind\s+'ctrl-o:accept'\s*", ''
    $env:FZF_DEFAULT_OPTS = $env:FZF_DEFAULT_OPTS.Trim()
    if (-not $env:FZF_DEFAULT_OPTS) {
        Remove-Item Env:FZF_DEFAULT_OPTS -ErrorAction SilentlyContinue
    }
}

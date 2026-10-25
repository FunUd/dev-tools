function ff {
    [CmdletBinding()]
    param()

    # 必要な外部コマンドを確認
    foreach ($cmd in @('fd', 'fzf', 'bat')) {
        if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
            Write-Error "Required command not found: $cmd"
            return
        }
    }

    # fd / fzf は UTF-8 で入出力するが、Windows のコンソール既定は
    # Shift-JIS (CP932) のことがある。日本語パスが文字化けしないよう
    # ネイティブコマンドの入出力エンコーディングを一時的に UTF-8 にする。
    $utf8 = [System.Text.UTF8Encoding]::new($false)
    $oldConsoleEncoding = [Console]::OutputEncoding
    $oldOutputEncoding = $OutputEncoding

    try {
        [Console]::OutputEncoding = $utf8
        $OutputEncoding = $utf8

        # カレントディレクトリ以下を検索
        # .gitignore 等で除外されたファイルは通常検索対象外
        $items = @(
            fd --hidden `
                --exclude .git `
                --exclude node_modules `
                --exclude .venv `
                --exclude __pycache__ `
                . .
        )

        if ($LASTEXITCODE -ne 0 -or $items.Count -eq 0) {
            Write-Host '検索対象がありません。'
            return
        }

        # 一覧は「ファイル名 (ディレクトリ)」+ TAB + 実パス に加工する
        # （深いパスでもファイル名が隠れないようにするため。選択値はTAB区切りの2列目を使う）
        $display = foreach ($item in $items) {
            $trimmed = $item.TrimEnd('/', '\')
            $slashIndex = $trimmed.LastIndexOfAny([char[]]@('/', '\'))
            if ($slashIndex -ge 0) {
                $name = $trimmed.Substring($slashIndex + 1)
                $dir = $trimmed.Substring(0, $slashIndex) -replace '^[.][/\\]', ''
            }
            else {
                $name = $trimmed
                $dir = '.'
            }
            $suffix = if ($item.EndsWith('/') -or $item.EndsWith('\')) { '/' } else { '' }
            "$name$suffix  ($dir)`t$item"
        }

        # fzf: Enter で開く・移動、Ctrl+E で実行
        # --height は指定しない。Windows の fzf は --height を付けると
        # LightRenderer になり、IME の変換確定 Enter が ESC として届いたり、
        # 確定した日本語が文字化けしたりする（fzf #3799 / #3951）。
        # 全画面の tcell レンダラーなら日本語入力と Enter が正しく動く。
        $result = @(
            $display | fzf `
                --layout=reverse `
                --border `
                --scheme=path `
                --delimiter='\t' `
                --with-nth=1 `
                --prompt='ff> ' `
                --header='Enter: 開く/移動  |  Ctrl+E: 実行  |  Esc: 中止' `
                --with-shell 'sh -c' `
                --preview='bat --color=always --style=numbers -- {2} 2>/dev/null' `
                --preview-window='right,50%,border-left' `
                --expect=ctrl-e
        )
    }
    finally {
        [Console]::OutputEncoding = $oldConsoleEncoding
        $OutputEncoding = $oldOutputEncoding
    }

    if ($result.Count -eq 0) {
        return
    }

    # Ctrl+E の場合は先頭にキー名が返る
    $execute = $result.Count -ge 2 -and $result[0] -eq 'ctrl-e'

    if ($execute) {
        $selected = $result[1]
    }
    else {
        $selected = $result[-1]
    }

    if ([string]::IsNullOrWhiteSpace($selected)) {
        return
    }

    # TAB区切りの2列目（実パス）を取り出す
    $selected = ($selected -split "`t")[-1]

    $path = Join-Path (Get-Location).Path $selected

    if (-not (Test-Path -LiteralPath $path)) {
        Write-Warning "ファイルが見つかりません: $path"
        return
    }

    # Enter: ディレクトリなら移動
    if (-not $execute -and
        (Test-Path -LiteralPath $path -PathType Container)) {
        Set-Location -LiteralPath $path
        return
    }

    # Enter: ファイルなら VS Code で開く
    if (-not $execute) {
        if (Get-Command code -ErrorAction SilentlyContinue) {
            code --reuse-window -- "$path"
        }
        else {
            Invoke-Item -LiteralPath $path
        }
        return
    }

    # Ctrl+E: 明示的な確認後にのみ実行（誤押下によるトロイ実行を防止）
    $confirm = Read-Host "実行しますか? [y/N] $path"
    if ($confirm -ne 'y' -and $confirm -ne 'Y') {
        Write-Host 'キャンセルしました。'
        return
    }

    switch ([IO.Path]::GetExtension($path).ToLowerInvariant()) {
        { $_ -in '.exe', '.com' } {
            & $path
        }
        { $_ -in '.bat', '.cmd' } {
            & $path
        }
        '.ps1' {
            & $path
        }
        '.py' {
            if (Get-Command python -ErrorAction SilentlyContinue) {
                python -- "$path"
            }
            else {
                Write-Warning 'Python が見つかりません。'
            }
        }
        default {
            Write-Warning "実行対象外の拡張子です: $path"
        }
    }
}

function gwt {
    [CmdletBinding()]
    param()

    # 必要な外部コマンドを確認
    foreach ($cmd in @('git', 'fzf')) {
        if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
            Write-Error "Required command not found: $cmd"
            return
        }
    }

    # git / fzf は UTF-8 で入出力するため、日本語の worktree パスや
    # ブランチ名が文字化けしないよう、ネイティブコマンドの入出力
    # エンコーディングを一時的に UTF-8 にする。
    $utf8 = [System.Text.UTF8Encoding]::new($false)
    $oldConsoleEncoding = [Console]::OutputEncoding
    $oldOutputEncoding = $OutputEncoding

    try {
        [Console]::OutputEncoding = $utf8
        $OutputEncoding = $utf8

        # git リポジトリの中か確認
        git rev-parse --show-toplevel *> $null
        if ($LASTEXITCODE -ne 0) {
            Write-Warning 'git リポジトリの中ではありません。'
            return
        }

        # worktree 一覧を解析（porcelain 形式）
        $entries = [System.Collections.Generic.List[object]]::new()
        foreach ($line in @(git worktree list --porcelain)) {
            if ($line -like 'worktree *') {
                $entries.Add([pscustomobject]@{
                        Path   = $line.Substring(9).Trim()
                        Branch = 'detached'
                        Bare   = $false
                    })
                continue
            }
            if ($entries.Count -eq 0 -or [string]::IsNullOrEmpty($line)) { continue }
            $cur = $entries[-1]
            if ($line -like 'branch *') { $cur.Branch = $line.Substring(7) -replace '^refs/heads/', '' }
            elseif ($line -eq 'bare') { $cur.Bare = $true }
        }
        $entries = @($entries | Where-Object { -not $_.Bare })

        if ($entries.Count -eq 0) {
            Write-Warning '選択できる worktree がありません。'
            return
        }

        # 表示行（フォルダ名 + ブランチ）とパス（隠しフィールド）をタブ区切りで作る
        $current = ((git rev-parse --show-toplevel) -replace '\\', '/').TrimEnd('/')
        $items = foreach ($e in $entries) {
            $mark = if ($e.Path.TrimEnd('/') -eq $current) { '*' } else { ' ' }
            "$mark $(Split-Path -Leaf $e.Path)  [$($e.Branch)]`t$($e.Path)"
        }

        # fzf: Enter で worktree を選択
        # --height は指定しない（Windows の LightRenderer は日本語 IME 入力を壊すため）。
        $result = @(
            $items | fzf --no-sort `
                --delimiter='\t' `
                --with-nth=1 `
                --layout=reverse `
                --border `
                --scheme=path `
                --prompt='worktree> ' `
                --header='Enter: 移動先を選択  |  Esc: 中止' `
                --with-shell 'sh -c' `
                --preview='git -C {2} -c color.status=always status -sb 2>/dev/null; git -C {2} log -5 --oneline --decorate --color=always 2>/dev/null'
        )

        if ($result.Count -eq 0) {
            return
        }

        $worktreePath = ($result[-1] -split "`t")[-1]

        # root 自体と、その直下にあるディレクトリを移動先候補にする
        $destinationItems = [System.Collections.Generic.List[string]]::new()
        $destinationItems.Add("[root]`t$worktreePath")
        foreach ($directory in @(Get-ChildItem -LiteralPath $worktreePath -Directory | Sort-Object Name)) {
            $destinationItems.Add("$($directory.Name)/`t$($directory.FullName)")
        }

        $destinations = @(
            $destinationItems | fzf --no-sort `
                --delimiter='\t' `
                --with-nth=1 `
                --layout=reverse `
                --border `
                --scheme=path `
                --prompt='directory> ' `
                --header='Enter: 移動  |  Ctrl+E: VS Code で開く  |  Esc: 中止' `
                --expect=ctrl-e `
                --with-shell 'sh -c' `
                --preview='git -C {2} -c color.status=always status -sb 2>/dev/null; git -C {2} log -5 --oneline --decorate --color=always 2>/dev/null'
        )

        if ($destinations.Count -eq 0) {
            return
        }

        $open = $destinations.Count -ge 2 -and $destinations[0] -eq 'ctrl-e'
        $path = ($destinations[-1] -split "`t")[-1]

        if ($open) {
            if (Get-Command code -ErrorAction SilentlyContinue) {
                code -n -- "$path"
            }
            else {
                Write-Warning "VS Code (code) が見つかりません: $path"
            }
            return
        }

        Set-Location -LiteralPath $path
    }
    finally {
        [Console]::OutputEncoding = $oldConsoleEncoding
        $OutputEncoding = $oldOutputEncoding
    }
}

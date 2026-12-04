# PowerShell 関数

開発作業用の PowerShell 関数置き場。git エイリアス（`/.gitconfig`）とは独立。

## 構成

```text
powershell/
  DevTools.psm1      # ローダー（Functions/*.ps1 を読み込む）
  Functions/
    ff.ps1           # 1関数=1ファイルで追加
```

## 導入（$PROFILE に1行）

```powershell
Import-Module '<このリポジトリのパス>/powershell/DevTools.psm1'
```

## 関数一覧

| 関数 | 説明 | 依存 |
| ---- | ---- | ---- |
| `ff` | `fd` + `fzf` + `bat` でファイルを探す。Enter: 開く/移動、Ctrl+E: 実行 | fd, fzf, bat, code（任意） |
| `gwt` | `git worktree` を選び、rootまたは直下のディレクトリへ移動する。Enter: 選択先へ移動、Ctrl+E: 選択先を VS Code で開く | git, fzf, code（任意） |
| `cpf` | `fd` + `fzf` でファイルを選んでパスをコピーする。Enter: コピー、Tab: 複数選択 | fd, fzf, bat |

## fzf の日本語入力（IME）について

Windows の fzf は `--height` を付けると LightRenderer を使う。
LightRenderer は Windows の IME 入力を正しく扱えず、日本語の変換確定に
使った Enter が ESC として fzf に届いて即終了したり、確定した文字列が
文字化けしたりする（fzf #3799 / #3951）。

このリポジトリの fzf 呼び出し（`ff` / `gwt` / `cpf`、および `.gitconfig` の
git エイリアス）は `--height` を付けず、全画面の tcell レンダラーを使う。
そのため日本語入力は次のように動く。

- 日本語の変換確定: Enter（この Enter は fzf に届かない）
- 選択確定: もう一度 Enter
- ASCII のみのクエリ: Enter 1 回で確定
- Esc: 中止

`ff` / `gwt` / `cpf` は fd / git / fzf の入出力を一時的に UTF-8 にするので、
日本語のファイル名やブランチ名も文字化けしにくい。

### 注意

- fzf の呼び出しに `--height` を追加しない。付けると日本語入力が壊れる。
- `FZF_DEFAULT_OPTS` に `--height` を設定している場合は外す。
- 候補を `... | fzf` のように直接パイプで渡さない。Windows の fzf は
  パイプ入力を読みながら全画面表示すると、矢印キーを押した瞬間に終了する
  ことがある（fzf #3346）。`.gitconfig` の各エイリアスは、いったん
  `candidates` 変数に候補を格納してから `printf ... | fzf` に渡している。
  この形を崩さない。
- 旧バージョンの `enter:transform` バインドが `FZF_DEFAULT_OPTS` に残っていると
  Enter が1回余分に必要になる。`DevTools.psm1` は読み込み時に旧バインドを
  自動で取り除く。反映されない場合は新しいシェルを開く。
- git エイリアスは `.gitconfig` 側で `--height` を外してある。Git Bash など
  PowerShell 以外から使う場合も追加設定は不要。

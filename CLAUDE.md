# CLAUDE.md

notify-slack をコーディングエージェントが扱うための要点をまとめる。利用者向けの
使い方は [README.md](README.md) を参照。

## 概要

標準入力やコマンドの出力、ファイルを Slack に投稿する CLI。実体は `main.go` 1 本。

## アーキテクチャ

- `main()`: env 読み込み → `kingpin.Parse()` → `run()`。
- `run(stdin) (int, error)`: 投稿本体。第 1 戻り値がプロセスの終了コード
  （コマンドモードではコマンドの終了コードを引き継ぐ。それ以外は 0）。
- 3 つの入力モード:
  - 標準入力: stdin を投稿する（空なら投稿しない）。
  - コマンド実行: 位置引数（`-- <command>`）を実行し、結合出力(stdout+stderr)を
    投稿する（`runCommandMode` / `runCommand` / `buildCommandMessage`）。
  - ファイル添付: `-f` でアップロードし、stdin を添付コメントにする（stdin が空なら
    アップロードもしない）。
- env 読み込み: `loadEnv` が `kingpin.Parse` の前に dotenv を反映する
  （`-e` 指定、なければ `./.env` → `/etc/notify-slack.env`）。既存の環境変数は
  上書きしない。パスは `envFilePathFromArgs` が `os.Args` から直接抽出する
  （`--` 以降は走査しない）。

## 開発コマンド

ホストで直接 `go`（go.mod の go ディレクティブを満たすバージョン）が使える。

```bash
go build ./...                    # ビルド
go test ./...                     # テスト
go vet ./...                      # vet
gofmt -l .                        # フォーマット確認（修正は gofmt -w .）
go tool -modfile=tools/go.mod golangci-lint run ./...   # lint
go tool -modfile=tools/go.mod govulncheck ./...         # 既知脆弱性チェック
```

## ツール管理

**ツールは別 module に置き、ルートの go.mod へ戻さない。** ルートに置くと、MVS でツールの
依存が配布するバイナリの依存の版を引き上げうる。repo のルートで `-modfile` を付けて呼ぶ
（`-modfile` でも `./...` はルートの module を指す）。個別に `go install` しない。

- 開発ツール（`golangci-lint` / `govulncheck`）は `tools/go.mod`
- リリースのツール（`goreleaser` / `gocredits`）は `tools/release/go.mod`

```bash
go tool -modfile=tools/release/go.mod goreleaser check   # .goreleaser.yaml の検査
go tool -modfile=tools/release/go.mod gocredits .        # CREDITS の中身を出す
```

- Dependabot は `/tools` と `/tools/release` を別の項目で見る（`dependabot.yml`）
- **`tools/go.mod` と `tools/release/go.mod` の go の行（と toolchain の行）はルートと
  同じにする。** ルートの go を上げるときはこちらも上げる（CI の `goreleaser-check` の
  ジョブが食い違いを落とす）
- tidy は module ごとに要る。`go mod tidy`、`go mod tidy -C tools`、
  `go mod tidy -C tools/release` の 3 つで、CI が `-diff` で 3 つとも確かめる

## テスト規約

- 実 Slack API を叩かない。純粋関数と、投稿を伴わない経路だけを検証する。
- テーブル駆動。純粋関数は `t.Parallel()` を付ける。グローバルフラグや環境変数を
  触るテストは非並列にし、`t.Setenv` か `withUnsetEnv` で後始末する。
- `MsgOption` の検証は `slack.UnsafeApplyMsgOptions`（ネットワークに出ない）。

## コミット規約

- 日本語。1 行目に要約、2 行目を空行、3 行目以降に動機（なぜ）を書く。
- コード変更時は build / vet / gofmt / test / lint を通してからコミットする。
- 丸数字（①②③）は使わない。
- **main へ直接 push しない。** ブランチを切って PR を作る。tagpr はマージされた PR から
  リリース PR を組み立てるので、直接 push した変更はリリースの確認から漏れる。
- 利用者に届く変更を入れる PR では、`CHANGELOG.md` の `## [Unreleased]` に項目を足す
  （下の「リリース手順」）。

## scripts/tagpr

[kan/tagpr-scripts](https://github.com/kan/tagpr-scripts) を git subtree で取り込んだもの。
使い方は同梱の README.md と AGENTS.md にある。

- **`scripts/tagpr/` の中は編集しない。** 直すときは kan/tagpr-scripts を直し、こちらへは
  次で取り込む（subtree は `commit.gpgsign` が効かないので `-S` を付ける）。

  ```bash
  git subtree pull -S --prefix=scripts/tagpr https://github.com/kan/tagpr-scripts.git main --squash
  ```

- **同じ PR で、`tagpr.yml`、`tagpr-label.yml`、`release.yml`（2 行）の
  `uses: kan/tagpr-scripts/...@<SHA>` をすべて、取り込んだ tagpr-scripts の commit に上げる。** squash のコミットのメッセージにある
  `git-subtree-split` の SHA（notify-slack の squash やマージのコミットの SHA ではない）。
  揃えておけば、`scripts/tagpr/.github/workflows/tagpr.yml` の写しが動いているものと同じになる。
  揃っているかは CI が `node scripts/tagpr/verify-subtree.mjs` で確かめる。コミットした後に
  repo のルートで手でも走らせられる（`HEAD` を読むので、作業ツリーの変更は見ない）。
- **取り込む PR はマージコミットでマージする。** squash すると subtree が前回の取り込みを
  見つけられず、次の `git subtree pull` が壊れる。
- 取り込みは CHANGELOG に書かない（利用者に届く変更ではない）。

## CI / ワークフロー

- `.github/workflows/ci.yml`: push(main) / PR で gofmt / `go mod tidy -diff` / vet / test /
  golangci-lint を回す。`scripts/tagpr/` と tagpr.yml の呼ぶ行の SHA の照合（`verify-subtree.mjs`）もする。
  tidy はルート、`tools`、`tools/release` の 3 つを見る。`goreleaser check` も回す（`.goreleaser.yaml` は
  タグを出すときにしか読まれないため）。
- `.github/workflows/security.yml`: push / PR / 週次で govulncheck。
- `.github/workflows/tagpr.yml`: push(main) でリリース PR を作り直す。リリース PR の
  マージでタグを打ち、`release.yml` をそのタグで `workflow_dispatch` で起動する
  （GITHUB_TOKEN で push したタグでは `push: tags` が起動しないため）。
  **中身は kan/tagpr-scripts の共通の workflow を呼ぶジョブだけ**（kan/tagpr-scripts#6）。
  `go-credits: true` で、共通の workflow が gocredits（依存のコード）を書き込み権限の無いジョブで
  走らせ、`CREDITS` を渡す（kan/tagpr-scripts#17）。リリース PR の中身は
  `scripts/tagpr/release-prepare.mjs --changelog-only --credits`（`.tagpr` の `postVersionCommand`）が
  作る。CHANGELOG の節を書き換え、`CREDITS` を差し替える。検査を済ませてから書くので、
  落ちるときは何も書き換えない。落ちた run ではリリース PR を draft にする。
  タグを打った run では、そのタグを annotated に打ち直してから `release.yml` を起動する。
  動きと落ちたときの扱いは、tagpr-scripts の README の「The tagpr workflow」。
  - 呼ぶ行は commit の SHA で書き、subtree と揃える（上の「scripts/tagpr」）。
    `actions.lock` は別の repo の reusable workflow を固定しない。中の action（tagpr など）は
    tagpr-scripts の `actions.lock` が固定する
  - **Dependabot にはこの行を上げさせない**（`dependabot.yml` の `ignore`）。SHA だけが
    上がると、subtree の写しと実際に動く workflow が食い違う。ignore を外さないこと
  - 呼ぶジョブには権限を 4 つとも書き、`concurrency` は付けない（run を並べるのは
    共通の workflow。呼ぶ側にも付けると deadlock として止まる）
- `.github/workflows/tagpr-label.yml`: リリース PR のラベルを付け外ししたら
  （`pull_request` の `labeled` / `unlabeled`）、リリース PR を draft にし、`tagpr.yml` を
  `workflow_dispatch` で起動して作り直させる。これも kan/tagpr-scripts の共通の workflow を
  呼ぶだけ（kan/tagpr-scripts#3）。
  - **`on:` を `pull_request_target` に戻さない。** public repo では GitHub が既定のポリシーで止め、
    run が `startup_failure` になる。共通の workflow も `pull_request` 以外では落ちる（kan/tagpr-scripts#18）
  - 呼ぶ行の SHA は `tagpr.yml` と同じにする（`verify-subtree.mjs` がこちらも照合する）
  - 権限は `actions: write` と `pull-requests: write`。何も checkout しない
  - `tagpr.yml` の名前と `workflow_dispatch:` を消さない（これが起動する）
- `.github/workflows/release.yml`: タグで起動する。**中身は kan/tagpr-scripts の共通の workflow
  （`build-go.yml` と `release-go.yml`）を呼ぶジョブだけ**（kan/tagpr-scripts#17）。呼ぶ行の SHA は
  `tagpr.yml` と同じにする（`verify-subtree.mjs` がこちらも照合する）。動きと再実行の仕方は、
  tagpr-scripts の README の「The Go release workflows」。書き込み権限を持つジョブではビルドしない。
  - `build`（`build-go.yml`）: `check` のジョブ（`contents: read` だけ）で、タグが `vX.Y.Z` の形で
    main の上にあるか（`release-tag.mjs`。プレリリースかもここで決める）、CHANGELOG の節があるか、
    `CREDITS` が最新かを確かめる。gocredits（依存のコード）は attestation に署名できるジョブではなく
    ここで走る。続く `build` のジョブで、走っている Go が go.mod の版と同じかを確かめ、
    `goreleaser release --skip=publish` でアーカイブを作り、build provenance の attestation を付ける。
    GoReleaser に token は渡さない
  - `release`（`release-go.yml`、`contents: write`）: CHANGELOG の節を本文にして Release を draft で作り、
    アーカイブを載せてから公開する。前の試行が残した Release を見て、draft なら作り直し、
    公開済みなら何もしない
  - **attestation の署名元は `kan/tagpr-scripts/.github/workflows/build-go.yml`**。reusable workflow が
    署名した attestation は、`gh attestation verify` に `--signer-workflow`（か `--signer-repo`）を
    渡さないと通らない。1.1.6 までは notify-slack の `release.yml` が署名したので、`--repo` だけで確かめる
  - **immutable releases を有効にしてある。** 公開した Release のアセットとタグは変えられない
    （Release の削除はできる）。アセットを載せるのは draft の間だけ
  - **ビルドは再現可能にしてある**（`.goreleaser.yaml` の `-trimpath`、`mod_timestamp`、アーカイブ内の
    時刻と所有者）。再実行で同じアーカイブができるので、attestation の付いたものと食い違わない。
    GoReleaser の版を上げるとアーカイブのバイトが変わりうるので、上げるのはリリースの間にする
  - `.goreleaser.yaml` の `before.hooks` で tree を書き換えない（`go mod tidy` を入れない）。
    タグが持つものをそのままビルドする。tidy のし忘れは CI が拾う
- `.github/workflows/toolchain.yml`: 週次で go.mod の go ディレクティブが最新の
  安定版 Go かを確かめる（Dependabot は go ディレクティブを上げない）。
- `.github/workflows/verify-lockfile.yml`: push(main) / PR で `actions.lock` が
  ワークフローと一致しているかを `gh actions-lock --verify` で確かめる。
- Actions は `.github/workflows/actions.lock`（workflow lockfile）でコミットを
  固定する。`uses:` を足したり変えたりしたら `gh actions-lock` を再実行し、
  lockfile も一緒にコミットする。lockfile は手で編集しない。拡張は、verify-lockfile.yml の
  `gh extension install github/gh-actions-lock --pin <版>` と同じ版を入れる（版は `--pin` を見る）。

## リリース手順

**リリースは tagpr のリリース PR をマージして始める。**
`CHANGELOG.md` の節の書き換えとタグは、リリース PR とワークフローが行う。
**「CHANGELOG に vX.Y.Z を追加」のコミットを手で作らない。タグも手で打たない**
（打ち直すときを除く。下の 3）。
設定は `.tagpr`、CHANGELOG の処理は `scripts/tagpr/`（上の「scripts/tagpr」）。

1. **変更を入れる PR で CHANGELOG を書く**

   利用者に届く変更は、その PR で `## [Unreleased]` に足す。**この節がそのまま
   GitHub のリリースノートになる。** 項目の中のリンクはインラインで書く（参照形式の
   リンクの定義は節の外にあるので、リリースノートではリンクにならない）。末尾の
   リンク定義はリリース PR が版ごとに足すので、手で足さない。

2. **リリース PR を確かめる**

   ```bash
   gh pr list --label tagpr --state open --json number,title,headRefName
   gh run list --workflow tagpr.yml --branch main -L 3
   ```

   - **最新の tagpr の run が success であること。** 失敗した run はリリース PR を
     draft にする（成功した run がどれを ready に戻し、どれを閉じるかは、下の 3 の
     「The tagpr workflow」）。失敗していたら
     `scripts/tagpr/release-prepare.mjs` の出力を読む
     - `--credits needs TAGPR_ARTIFACT_DIR to hold the generated CREDITS file` なら、共通の
       workflow の `Generate CREDITS` のジョブが落ちたか、artifact を受け取れていない。そのジョブの
       ログを見て直すか、run を再実行する
     - それ以外は `release-prepare.mjs` が CHANGELOG を拒んでいる。CHANGELOG を直す PR を
       main にマージすると作り直される
   - **版（PR のタイトル）が正しいこと。** 既定は patch。前回のリリース以降に
     マージした PR が `enhancement` ラベルを持っていれば minor になる
     （`.tagpr` の `minorLabels`）。手で変えるときはリリース PR にラベルを付ける。
     `tagpr-label.yml` がリリース PR を draft にして作り直し、ready に戻す
     （`gh workflow run` は要らない）。作り直しの run が success になるのを待ってからマージする

     ```bash
     gh pr edit <番号> --add-label tagpr:minor
     ```

   - **PR のタイトルの版と CHANGELOG の見出しの版が一致していること。** タグの版は
     マージの時点のラベルで決まり、見出しは最後に作り直した時点の版のまま。
     食い違ったままマージすると、タグは打たれるが `release.yml` が節を見つけられずに
     止まる
   - Files changed が `CHANGELOG.md`（見出しとリンク定義）と `CREDITS` だけであること
     （`CREDITS` は依存が変わっていなければ差分が無い）
   - 節を直すときは、リリース PR のブランチではなく **main の `## [Unreleased]` を
     直す**（ブランチは tagpr が作り直すたびに main から作られる）
   - 見出しの日付は、tagpr が最後にリリース PR を作り直した日（日本時間）。マージする
     日と違えば `gh workflow run tagpr.yml --ref main` で作り直す
   - minor 以上の版では、`SECURITY.md` のサポート対象（最新のマイナー系列）を
     先に main で更新しておく
   - リリース PR の CI は承認待ち（`action_required`）で止まることがある
     （GITHUB_TOKEN が作った PR のため）。そのときは今の head の run を承認する
     （`gh api -X POST repos/kan/notify-slack/actions/runs/<id>/approve`）

3. **リリース PR をマージする**

   ```bash
   gh pr merge <番号> --squash --delete-branch
   git switch main && git pull --ff-only
   gh run list --workflow tagpr.yml --commit "$(git rev-parse HEAD)" -L 1
   gh run list --workflow release.yml -L 1
   ```

   マージの push で走る tagpr の run がマージコミットにタグを打ち（annotated に
   打ち直す）、同じ run が `release.yml` をそのタグで起動する。**タグが打たれるまで
   main へほかの PR をマージしない。** tagpr の run は前の run が終わるまで待ち、待っている
   run は新しい push の run に置き換えられる（cancelled になる）。置き換えられたら、
   次の tagpr の run がマージコミットの run を再実行してタグを打たせる（手で再実行しなくてよい）。
   **手で `gh run rerun <run-id>` するのは、次の run がそれをできなかったとき（警告を出して
   「already has `## [X.Y.Z]`」で赤になったとき）だけ。** マージコミットの tagpr のジョブが
   cancelled ではなく落ちていたら、原因を直してから手で再実行する。どの場合も、版だけ上がった
   リリース PR が draft で残ることがある。draft を手で外さず、マージもしない。

   **タグを打った後で run が落ちたとき（annotated への打ち直し、`release.yml` の起動）と、
   残ったリリース PR の扱いは、[scripts/tagpr/README.md](scripts/tagpr/README.md) の
   「The tagpr workflow」に従う。** 復旧の手順をここへ書き写さない（tagpr の版が変わるたびに
   写しがずれるため）。README を読むときの notify-slack の事情は次の 2 つ。

   - README の `release-workflow` は `release.yml`
   - `release.yml` は `push: tags` でも起動する。手でタグを push したときは
     `gh workflow run` を重ねない（同じタグで 2 回走る）

   リリースの直後は `## [Unreleased]` が空になる。次に CHANGELOG を書くまで、main への
   push の tagpr の run は tagpr を走らせず、「tagpr is not run」の notice を出して success で
   終わる（リリース PR は作られない）。`workflow_dispatch` の run は tagpr を走らせるので、
   この間に `gh workflow run tagpr.yml` すると `## [Unreleased]` が空で失敗する。

4. **Release の成果物と本文を確かめる**

   `release.yml` が各プラットフォーム（linux / darwin / windows × amd64 / arm64）の
   アーカイブと `checksums.txt` を Release に載せる。
   [Releases](https://github.com/kan/notify-slack/releases) で成果物と本文を確かめる。
   Release の本文は `node scripts/tagpr/release-notes.mjs vX.Y.Z` の出力と同じ。
   attestation は次で確かめる。

   ```bash
   gh attestation verify notify-slack_X.Y.Z_linux_amd64.tar.gz --repo kan/notify-slack \
     --signer-workflow kan/tagpr-scripts/.github/workflows/build-go.yml
   ```

   **`release.yml` の `release` が落ちたら、run を再実行する**（`gh run rerun <run-id> --failed`）。
   draft が残っていれば作り直し、公開済みなら何もしない。**`build` が渡すアーカイブと本文の
   artifact は 7 日で消える。** 7 日を過ぎたら `--failed` を付けずに run の全体を再実行する。
   再現可能なビルドなので、同じアーカイブができる。

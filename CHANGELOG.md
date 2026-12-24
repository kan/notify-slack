# Changelog

このプロジェクトの主な変更点を記録する。形式は
[Keep a Changelog](https://keepachangelog.com/ja/1.1.0/) に準拠し、
バージョンは [Semantic Versioning](https://semver.org/lang/ja/) に従う。

## [Unreleased]

## [1.2.0] - 2026-12-24

### Changed

- リリースのアーカイブの形を変えた。取得と展開を自動化しているスクリプトは、合わせて直す必要がある。バイナリの作り方と、アーカイブの拡張子より前の名前は変わらない。
  - 中身は、アーカイブと同じ名前のディレクトリ（`notify-slack_<version>_<os>_<arch>/`）に入る。これまでは直下に並んでいた。
  - macOS 向けは `.tar.gz` ではなく `.zip` になる。

## [1.1.7] - 2026-12-12

### Security

- ビルドに使う Go を 1.27.5 に引き上げた。1.27.4 の標準ライブラリには、govulncheck が到達可能と判定する脆弱性が 4 件（GO-2026-7038 / GO-2026-7049 / GO-2026-7051 / GO-2026-7052）あり、いずれも 1.27.5 で修正されている。対象は `encoding/json` と `net/http`。動作の変更はなく、配布バイナリの再ビルドが目的。

### Changed

- slack-go/slack を 0.36.0 に更新した。0.36.0 の互換性の無い変更は RTM と Events API の型、JSON のデコードの挙動に関するもので、notify-slack の動作は変わらない。

### Infrastructure

- 開発ツール（golangci-lint、govulncheck）をルートの `go.mod` から別 module の `tools/go.mod` へ移した。配布するバイナリの依存の版は変わらない。
- リリースの workflow を [kan/tagpr-scripts](https://github.com/kan/tagpr-scripts) の共通の workflow に切り替えた。アーカイブの中身は変わらない。attestation の署名元の workflow は `kan/tagpr-scripts/.github/workflows/build-go.yml` になる。`gh attestation verify` には `--signer-workflow kan/tagpr-scripts/.github/workflows/build-go.yml` も渡す（README）。

## [1.1.6] - 2026-11-17

### Added

- ライセンスを ISC License と定め、`LICENSE` を置いた。リリースのアーカイブには `LICENSE` と、バイナリに含まれる依存のライセンスをまとめた `CREDITS` を同梱する。
- リリースのアーカイブに build provenance の attestation を付けた。`gh attestation verify <アーカイブ> --repo kan/notify-slack` で、GitHub Actions でこのリポジトリのタグからビルドされたことを確かめられる。

### Changed

- リリースのアーカイブを再現可能にした。同じタグからは同じアーカイブ（`checksums.txt` の値）ができる。バイナリはビルドしたマシンのパスを含まなくなり、アーカイブ内のファイルの時刻と所有者はコミットの時刻と root に固定される。
- slack-go/slack を 0.35.0 に更新した。0.35.0 は `InteractionCallbackParse` が署名の対象外の URL クエリから payload を読んでいた問題（[GHSA-pj2x-fjjr-q84c](https://github.com/slack-go/slack/security/advisories/GHSA-pj2x-fjjr-q84c)）の修正を含む。notify-slack は `InteractionCallbackParse` を使わないので、この問題の影響は受けない。

### Security

- ビルドに使う Go を 1.27.4 に引き上げた。1.27.4 は cgo、`go` コマンド、コンパイラ、リンカ、`net/http` パッケージのセキュリティ修正を含む。notify-slack は Slack との通信に `net/http` を使うので、配布バイナリを修正済みの Go で作り直す。

## [1.1.5] - 2026-11-07

### Changed

- slack-go/slack を 0.34.0 に更新した。

## [1.1.4] - 2026-11-05

### Changed

- slack-go/slack を 0.30.1 に更新した。0.30.1 は `GetFile` が Slack 以外の URL にもトークンを送っていた問題（[GHSA-3q3v-34v2-g88f](https://github.com/slack-go/slack/security/advisories/GHSA-3q3v-34v2-g88f)）の修正を含む。notify-slack は `GetFile` を使わないので、この問題の影響は受けない。

### Infrastructure

- リリースを [tagpr](https://github.com/Songmu/tagpr) で行うようにした。リリース PR をマージするとタグが打たれ、バイナリが配布される。
- GitHub のリリースノートを、コミットの一覧から CHANGELOG.md のその版の節に変えた。
- リリースのワークフローを、書き込み権限を持たないビルドのジョブと、Release を作るジョブに分けた。

## [1.1.3] - 2026-10-23

### Security

- ビルドに使う Go を 1.27.3 に引き上げた。1.27.3 は `crypto/x509` の
  セキュリティ修正（CVE-2026-111943）を含む。運用に懸念のある一部の中間
  CA 証明書を信頼しないようにする修正で、Slack との HTTPS 通信の証明書検証が
  対象になる。動作の変更はなく、配布バイナリの再ビルドが目的。

### Infrastructure

- GitHub Actions の依存を workflow lockfile（`actions.lock`）で固定し、
  lockfile のずれを検出するワークフローを追加した。
- go.mod の Go が最新の安定版かを週次で確かめるワークフローを追加した。

## [1.1.2] - 2026-10-19

### Security

- ビルドに使う Go を 1.27.2 に引き上げた。1.26.6 の標準ライブラリには、
  govulncheck が到達可能と判定する脆弱性が 9 件あり、いずれも 1.27.2 では
  修正されている。対象は GO-2026-6603 / 6605 / 6607 / 6608 / 6610 /
  6611 / 6612 / 6613 / 6617。動作の変更はなく、配布バイナリの
  再ビルドが目的。ソースからビルドする場合は Go 1.27 以上が必要になる。

### Changed

- slack-go/slack を 0.29.0 に更新した。

### Infrastructure

- golangci-lint を v2.15.0 に更新した（Go 1.27 への対応）。

## [1.1.1] - 2026-08-17

### Security

- ビルドに使う Go を 1.26.6 に引き上げた。1.26.5 の標準ライブラリには
  govulncheck が到達可能と判定する脆弱性が 4 件（GO-2026-6218 /
  GO-2026-6090 / GO-2026-5972 / GO-2026-5026）あり、いずれも 1.26.6 で
  修正されている。動作の変更はなく、配布バイナリの再ビルドが目的。

### Infrastructure

- GitHub Actions の setup-go を v7 に更新した。

## [1.1.0] - 2026-07-10

### Added

- 投稿先チャンネル / ユーザー名 / アイコンを環境変数からも指定できるように
  した（`SLACK_CHANNEL` / `SLACK_USER` / `SLACK_ICON`）。トークンの
  `SLACK_API_TOKEN` と同じく `-c` / `-u` / `-i` の代わりに使える。cron で
  投稿先やユーザーが毎行同じになりやすい場合に、環境変数（または dotenv）へ
  まとめて crontab の各行を短くできる。

## [1.0.0] - 2026-07-10

初回のタグ付きリリース。長く運用してきたベースを整備し、1.0.0 として公開する。

### Added

- 標準入力を Slack に投稿する。
- コマンド実行モード。`-- <command>` で指定したコマンドを実行し、結合出力
  (stdout+stderr) を投稿する。コマンドの終了コードを引き継ぐ。
- ファイル添付（`-f`）。標準入力の内容を添付コメントにする。
- dotenv 対応（`-e`、指定が無ければ `./.env` → `/etc/notify-slack.env`）。既存の
  環境変数は上書きしない。
- 投稿先チャンネル / ユーザー名 / アイコンの指定（`-c` / `-u` / `-i`）。

### Changed

- Go modules 化し、依存を現行版へ更新（slack-go/slack、kingpin v2、godotenv）。
- エラー時に panic せず、メッセージを標準エラーに出して終了コードを返すようにした。

### Security

- govulncheck による既知脆弱性チェックを CI に追加。
- SECURITY.md を追加し、脆弱性報告の窓口を用意。

### Infrastructure

- GitHub Actions で lint / test / govulncheck を実行する。
- GoReleaser により、タグ push で各プラットフォーム向けバイナリを配布する。
- Dependabot で go.mod と GitHub Actions を更新する。開発ツール
  （golangci-lint / goreleaser / govulncheck）は go.mod の tool ディレクティブで
  管理する。

[1.2.0]: https://github.com/kan/notify-slack/releases/tag/v1.2.0
[1.1.7]: https://github.com/kan/notify-slack/releases/tag/v1.1.7
[1.1.6]: https://github.com/kan/notify-slack/releases/tag/v1.1.6
[1.1.5]: https://github.com/kan/notify-slack/releases/tag/v1.1.5
[1.1.4]: https://github.com/kan/notify-slack/releases/tag/v1.1.4
[1.1.3]: https://github.com/kan/notify-slack/releases/tag/v1.1.3
[1.1.2]: https://github.com/kan/notify-slack/releases/tag/v1.1.2
[1.1.1]: https://github.com/kan/notify-slack/releases/tag/v1.1.1
[1.1.0]: https://github.com/kan/notify-slack/releases/tag/v1.1.0
[1.0.0]: https://github.com/kan/notify-slack/releases/tag/v1.0.0

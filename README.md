# n8n-extended

[n8n 公式 Docker イメージ](https://hub.docker.com/r/n8nio/n8n)に Docker CLI と ffmpeg を追加した拡張イメージです。n8n のワークフローからコンテナ操作や動画・音声処理を実行したい場合に利用できます。

公開イメージ: [mizucopo/n8n-extended](https://hub.docker.com/r/mizucopo/n8n-extended)

## 主な機能

- n8n 公式イメージをベースに使用
- Docker CLI を同梱
- ffmpeg を同梱
- n8n バージョンと任意の revision で識別する不変タグ、および `latest` タグを Docker Hub で公開

## 対応プラットフォーム

- `linux/amd64`

## クイックスタート

次のコマンドで n8n を起動します。データは `n8n_data` ボリュームに保存され、Execute Command ノードは既定で無効です。

```bash
docker run --rm -it \
  --name n8n \
  --platform linux/amd64 \
  -p 127.0.0.1:5678:5678 \
  -v n8n_data:/root/.n8n \
  mizucopo/n8n-extended:latest
```

起動後、Docker を実行しているマシンのブラウザーで <http://localhost:5678> を開いてください。

## データの永続化

この拡張イメージは `root` ユーザー（`HOME=/root`）で実行します。`N8N_USER_FOLDER` を変更していない場合、n8n の設定・暗号化キー・SQLite データベースは `/root/.n8n` に保存されます。クイックスタートと下記 Compose の例は、このディレクトリを名前付きボリュームに保存します。コンテナを再作成するときも、同じボリュームをマウントすればデータを引き継げます。Compose の `n8n_data` ボリュームは通常、Compose プロジェクトごとに作成されます。

以前の例の `/home/node/.n8n` へのマウントだけでは、このイメージの既定の保存先を永続化できません。既存環境では、コンテナを削除・再作成する前に実際の保存先とバックアップを確認してください。マウント先の変更だけでは既存データは移動しません。コンテナ内だけに残っているデータや暗号化キーを失わないよう、移行・復元を確認してから切り替えてください。`N8N_USER_FOLDER` などを変更している環境は、その設定に応じた保存先を使用してください。

## 追加設定（必要な場合のみ）

設定を追加する前に [セキュリティ](#セキュリティ) を確認してください。クイックスタートで起動中の場合は `Ctrl+C` で停止し、必要なオプションをイメージ名の前に追加して起動し直します。

### Execute Command ノードを有効にする

ワークフローから ffmpeg などのコマンドを実行する場合は、`-e NODES_EXCLUDE='["n8n-nodes-base.localFileTrigger"]'` を追加します。この設定では既定で無効の Local File Trigger を除外したまま、Execute Command を有効にします。既に `NODES_EXCLUDE` を設定している場合は、既存の除外リストから `n8n-nodes-base.executeCommand` だけを外してください。

コマンドは n8n コンテナ内で実行されます。同梱の ffmpeg を使うだけなら Docker ソケットは不要です。

### Docker デーモンに接続する

n8n コンテナ内の Docker CLI からコンテナやイメージを操作する場合に設定します。このイメージには Docker デーモンが含まれていません。

ホストの `/var/run/docker.sock` を使う場合は、`--mount type=bind,src=/var/run/docker.sock,dst=/var/run/docker.sock` を追加します。別の Docker デーモンを使う場合は、その接続先と認証を設定してください。Execute Command ノードから Docker CLI を使う場合は、ノードの有効化も必要です。

## Python コードを実行する

n8n 2.0 以降で Python の Code ノードを使用する場合は、External Task Runners が必要です。`n8nio/runners` のタグは、n8n と同じバージョンに揃えてください。

`.env` に使用するバージョンと共有トークンを設定します。

```dotenv
N8N_VERSION=x.y.z
N8N_EXTENDED_IMAGE_TAG=x.y.z
N8N_RUNNERS_AUTH_TOKEN=replace-with-a-random-secret
```

`x.y.z` はプレースホルダーです。利用する拡張イメージの元となる実際の n8n バージョンに置き換え、Task Runner のバージョンと揃えてください。

`N8N_EXTENDED_IMAGE_TAG` には利用する拡張イメージのタグを指定します。revision 付きのタグ（例: `x.y.z-r1`）を使用しても、`N8N_VERSION` には revision を付けません。

同じディレクトリに `compose.yml` を作成します。

```yaml
services:
  n8n:
    image: mizucopo/n8n-extended:${N8N_EXTENDED_IMAGE_TAG}
    platform: linux/amd64
    ports:
      - "127.0.0.1:5678:5678"
    environment:
      N8N_RUNNERS_ENABLED: "true"
      N8N_RUNNERS_MODE: external
      N8N_RUNNERS_BROKER_LISTEN_ADDRESS: 0.0.0.0
      N8N_RUNNERS_AUTH_TOKEN: ${N8N_RUNNERS_AUTH_TOKEN}
      N8N_NATIVE_PYTHON_RUNNER: "true"
    volumes:
      - n8n_data:/root/.n8n

  task-runners:
    image: n8nio/runners:${N8N_VERSION}
    environment:
      N8N_RUNNERS_TASK_BROKER_URI: http://n8n:5679
      N8N_RUNNERS_AUTH_TOKEN: ${N8N_RUNNERS_AUTH_TOKEN}
    depends_on:
      - n8n

volumes:
  n8n_data:
```

次のコマンドで起動します。

```bash
docker compose up -d
```

詳しい設定は [n8n の Task runners ドキュメント](https://docs.n8n.io/hosting/configuration/task-runners/)を参照してください。

## セキュリティ

Docker ソケットをマウントしたコンテナは、ホスト上の Docker デーモンを操作できます。また、Execute Command ノードは任意のコマンドを実行できます。信頼できる利用者だけがアクセスできる環境で使用し、認証、TLS、ネットワーク制限を設けずにインターネットへ直接公開しないでください。

詳細は [Docker Engine security](https://docs.docker.com/engine/security/) と [n8n の Execute Command ドキュメント](https://docs.n8n.io/integrations/builtin/core-nodes/n8n-nodes-base.executecommand/)を参照してください。

## ローカルでビルドする

`version` ファイルに記載された n8n バージョンを使用してビルドします。

```bash
docker build \
  --build-arg N8N_VERSION="$(cat version)" \
  --platform linux/amd64 \
  -t n8n-extended:local \
  .
```

## リリース

公開は repo-template の [Docker Project Release workflow](.github/workflows/docker-project-release.yml) を使います。[CONTRIBUTING.md](CONTRIBUTING.md) の upstream-revision 方針に従い、新しい PR を `main` へ squash merge すると、分類ラベルなしで現在の main 全体が採番・公開の対象になります。上流更新、Dockerfile や設定の変更、文書のみ・テストのみの変更も同じ扱いです。`publication.release_paths` の差分でも公開を抑止しません。待機中の複数 PR が一度の公開にまとまる場合があります。

新しい上流 n8n に更新するときは、`version` に使用する stable n8n バージョンを書き、`revision` を空にします。以下の `x.y.z` は実際の n8n バージョンに置き換えてください。

```bash
printf "x.y.z\n" > version
: > revision
```

`Dockerfile` 先頭の `ARG N8N_VERSION=...` も、`version` と同じ n8n バージョンへ更新します。

採番は [.github/release.json](.github/release.json) の `upstream-revision` scheme に従います。ラベルの分類で上流 n8n version を通常の SemVer patch/minor/major として進めません。同じ上流 version の修正では `version` と `revision` を手動で増やさず、Actions が次の `rN` を採番します。新しい上流の初回タグは `x.y.z`（`-r0` なし）、再公開は `x.y.z-r1` 以降です。既存の Git タグ・GitHub Release・Docker Hub タグと衝突すれば、未使用の revision まで進めます。既存 `2.42.4` は再使用しません。

公式イメージと Task Runner は revision なしの上流 version を使い、Docker イメージ・Git タグ・GitHub Release 名は同じ `<version>[-rN]` になります。採番commitとタグを先に確定してから、[イメージ宣言](.github/docker-project-build.json) に従って repo-template 共通処理が build・smoke・公開・Release 本文の生成を行います。N8NとAlpineのバージョン整合だけを[製品用の検査](scripts/verify-image-inputs.sh)で確認します。Docker品質CIはread-onlyで公開secretを使いません。

n8n 固有の処理は `Dockerfile` とこの hook（`quality`・`publish`・`notes`）に集約し、採番・公開管理・復旧・latest 昇格は共通パイプラインが担います。

途中失敗の復旧は**元の workflow run の再実行**を使います。新しい `workflow_dispatch` は過去の公開を復旧しません。同じ採番 commit が所有する公開済み image を検証し、不足工程だけを再開します。公開が未完了・部分失敗の間は image 所有記録 ref を保持し、既存 image を無条件に再公開しません。

公開と必要な Latest 昇格の成功後は、検証済みの証拠を Release 本文に保存・確認し、所有記録 ref を削除します。削除後の再実行では、証拠と公開計画・採番 SHA・現在の全 image の参照先・digest が一致した場合だけ記録を再生成し、証拠の欠落・不一致や照会失敗では停止します。古い run の再実行で Docker `latest` と GitHub latest Release を巻き戻しません。詳細は [共通公開・復旧手順](docs/release.md) を参照してください。

公開には Docker Hub のアクセストークン `DOCKERHUB_TOKEN` と、標準 `GITHUB_TOKEN` に採番commit・タグの直接pushを許す既存設定が必要です。上流更新の自動PRにも分類ラベルや分類理由は不要です。新しいマージ済み PR がなければ新しい番号は作らず、採番済みの同一runは元のcommit/tagを再利用します。

ローカルの品質確認は次のコマンドです（Docker Buildx、ShellCheck、Python 3.14、jqが必要）。

```bash
IMAGE_REPOSITORY=mizucopo/n8n-extended python3 .github/scripts/docker-image-pipeline.py quality
```

## ライセンス

[MIT License](LICENSE)

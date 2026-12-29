# n8n の設定とデータ管理

README の基本起動例から、データの保存先や追加の設定を変更する場合に使用します。

## セキュリティ

Docker ソケットをマウントしたコンテナは、ホスト上の Docker デーモンを操作できます。また、Execute Command ノードは任意のコマンドを実行できます。信頼できる利用者だけがアクセスできる環境で使用し、認証、TLS、ネットワーク制限を設けずにインターネットへ直接公開しないでください。

詳細は [Docker Engine security](https://docs.docker.com/engine/security/) と [n8n の Execute Command ドキュメント](https://docs.n8n.io/integrations/builtin/core-nodes/n8n-nodes-base.executecommand/)を参照してください。

## データの永続化

この拡張イメージは `root` ユーザー（`HOME=/root`）で実行します。`N8N_USER_FOLDER` を変更していない場合、n8n の設定・暗号化キー・SQLite データベースは `/root/.n8n` に保存されます。クイックスタートでは、このディレクトリのデータを `n8n_data` ボリュームに保存します。コンテナを再作成するときも、同じボリュームをマウントすればデータを引き継げます。

以前の例の `/home/node/.n8n` へのマウントだけでは、このイメージの既定の保存先を永続化できません。マウント先を変更してもデータは移動しません。**`--rm` で起動したコンテナは停止すると削除されます。** 停止・削除・再作成の前に、下の「旧マウント構成からの移行・復旧」に沿って実際の保存先を確認し、データを保全してください。

## 追加設定（必要な場合のみ）

設定を追加する前にセキュリティの注意事項を確認してください。README のクイックスタートどおり保存先を永続化できていることを確認してから、起動中の場合は `Ctrl+C` で停止し、必要なオプションをイメージ名の前に追加して起動し直します。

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

## 関連手順

- [旧マウント構成からの移行・復旧](data-migration.md)

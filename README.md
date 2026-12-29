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
- `linux/arm64`

両方に対応したタグでは、Docker がホストに合うイメージを選びます。以前に公開された固定タグには AMD64 版しかないものがあります。

## クイックスタート

次のコマンドで n8n を起動します。データは `n8n_data` ボリュームに保存され、Execute Command ノードは既定で無効です。

```bash
docker run --rm -it \
  --name n8n \
  -p 127.0.0.1:5678:5678 \
  -v n8n_data:/root/.n8n \
  mizucopo/n8n-extended:latest
```

起動後、Docker を実行しているマシンのブラウザーで <http://localhost:5678> を開いてください。

## データの永続化

このイメージは root ユーザーで起動し、既定の保存先は `/root/.n8n` です。以前の `/home/node/.n8n` へのマウントだけでは既定の保存先を永続化できません。**旧コンテナを停止・削除・再作成する前に**、文書索引の「設定とデータ管理」から移行手順を確認してください。

Docker ソケットを共有するとホストの Docker デーモンを操作できます。Execute Command や External Task Runners が必要な場合は「設定とデータ管理」のセキュリティ・追加設定に従ってください。

## 文書索引

- [設定とデータ管理](docs/usage.md)
- [イメージのビルド・保守](docs/image-maintenance.md)
- [用語と設計の前提](CONTEXT.md)
- [エージェントの作業指針](AGENTS.md)
- [MIT ライセンス](LICENSE)

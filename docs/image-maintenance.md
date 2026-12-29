# イメージのビルド・保守

## ローカルでビルドする

Docker Buildx と ShellCheck を用意し、リポジトリのルートで実行します。ホストのアーキテクチャに合わせてビルドし、ネットワークを遮断したコンテナで Docker CLI、ffmpeg、n8n の動作を確認します。

```bash
bash tests/docker_release_checks.sh
docker build --check .
docker build -t n8n-extended:local .
bash tests/docker_smoke.sh n8n-extended:local
```

## リリース

公開は repo-template の [Docker Release](../.github/workflows/docker-release.yml) を使います。公開する PR には [CONTRIBUTING.md](../CONTRIBUTING.md#リリース分類) に従って分類ラベルを付け、理由を本文に記載してください。`main` へ最後に squash merge した PR に分類ラベルがなければ公開を見送り、その変更は次回の公開に含めます。

新しい上流 n8n に更新するときは、`version` に使用する stable n8n バージョンを書き、`revision` を空にします。以下の `x.y.z` は実際の n8n バージョンに置き換えてください。

```bash
printf "x.y.z\n" > version
: > revision
```

`Dockerfile` 先頭の `ARG N8N_VERSION=...` も、`version` と同じ n8n バージョンへ更新します。

採番は [.github/release.json](../.github/release.json) の `upstream-revision` scheme に従います。ラベルの分類で上流 n8n version を通常の SemVer patch/minor/major として進めません。同じ上流 version の修正では `version` と `revision` を手動で増やさず、Actions が次の `rN` を採番します。新しい上流の初回タグは `x.y.z`（`-r0` なし）、再公開は `x.y.z-r1` 以降です。既存の Git タグ・GitHub Release・Docker Hub タグと衝突すれば、未使用の revision まで進めます。公開済みの固定タグは再使用しません。

公式イメージと Task Runner は revision なしの上流 version を使い、Docker イメージ・Git タグ・GitHub Release 名は同じ `<version>[-rN]` になります。PR と公開で [n8n と Alpine のバージョン整合](../scripts/verify-image-inputs.sh) を確認し、[スモークテスト](../tests/docker_smoke.sh) を実行します。PR の検査では公開用の認証情報を使いません。

途中失敗の復旧は元の workflow run の再実行を使います。候補・所有記録・Latest の復旧条件については [共通公開・復旧手順](release.md) を参照してください。

公開には Docker Hub のアクセストークン `DOCKERHUB_TOKEN` と、標準 `GITHUB_TOKEN` に採番commit・タグの直接pushを許す既存設定が必要です。自動作成された上流更新 PR も同じ公開条件に従います。新しいマージ済み PR がなければ新しい番号は作らず、採番済みの同一runは元のcommit/tagを再利用します。

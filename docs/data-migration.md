# 旧マウント構成からの移行・復旧

**旧コンテナを停止・削除・再作成する前に保存先を確認してください。** `--rm` で起動した場合は `Ctrl+C` で終了しても、コンテナ内だけのデータと匿名ボリュームが消えます。名前付きボリュームが残っても、そこにデータがあるとは限りません。

以下は同じ Docker ホストで、既存の拡張イメージのまま [現在の保存先](../README.md#データの永続化)に移す例です。コマンドは同じシェルで実行し、エラーが出たら先へ進まないでください。

## 1. 実際の保存先を調べる

`old` を対象のコンテナ名に置き換えます。環境変数には秘密情報が含まれるため、表示する項目を絞ります。

```bash
old=n8n
image=$(docker inspect -f '{{.Image}}' "$old")
docker inspect -f 'status={{.State.Status}} autoRemove={{.HostConfig.AutoRemove}} user={{.Config.User}}
{{range .Mounts}}{{println .Type .Name .Source "->" .Destination}}{{end}}
{{range .Config.Env}}{{$k := index (split . "=") 0}}
{{- if eq $k "HOME" "N8N_USER_FOLDER" "DB_TYPE" "DB_SQLITE_DATABASE"}}{{println .}}
{{- else if eq $k "N8N_ENCRYPTION_KEY" "N8N_ENCRYPTION_KEY_FILE" "N8N_USER_FOLDER_FILE" "DB_TYPE_FILE" "DB_SQLITE_DATABASE_FILE"}}{{println $k "set"}}
{{- end}}{{end}}' "$old"
```

`N8N_USER_FOLDER` を指定すると、その下に `.n8n` が作られます。例えば `/home/node` を指定すると `/home/node/.n8n` です。未指定なら通常は `$HOME/.n8n` で、このイメージの既定は `/root/.n8n` です。起動ユーザーや `HOME` を変更した場合、または `_FILE` 経由の指定がある場合は、元の起動設定も確認してください。

稼働中なら候補にあるファイル名だけを確認します。別の保存先や SQLite ファイル名を指定している場合は例を読み替えてください。

```bash
docker exec "$old" sh -c '
  for dir in /root/.n8n /home/node/.n8n "${N8N_USER_FOLDER:-$HOME}/.n8n"; do
    for file in config database.sqlite; do
      if [ -f "$dir/$file" ]; then echo "$dir/$file"; fi
    done
  done' | sort -u
```

| 確認結果 | 保全する場所 |
| --- | --- |
| 保存先が `/home/node/.n8n` で、そこに旧ボリュームがある | 旧ボリューム内のデータ |
| 保存先が `/root/.n8n` で、そこに現在のボリュームがある | 現在のボリューム内のデータ。同じマウントを維持できれば移動は不要 |
| 保存先が `/root/.n8n` で、マウントは `/home/node/.n8n` だけ | 旧コンテナ内の `/root/.n8n`。旧ボリュームも残す |

`->` の右側が保存先の親ディレクトリなら、そのマウント内にあります。バインドマウントでは左側のホストパスも控えます。候補が複数あれば個別に保全し、手順 3 で移行前のワークフローや最終更新内容と照合します。混ぜたり空のボリュームを元データに重ねたりしないでください。

既に旧コンテナがない場合、コンテナ内だけにあったデータはマウントの変更では戻りません。`docker volume ls` と元の起動設定で残っているボリュームやホストパスを探します。書き込み元を停止し、読み取り専用で取り出したデータか既存のバックアップを使って、手順 3 から復元を試してください。`image` には元の固定タグかイメージ ID を指定します。

## 2. 元データを残してバックアップする

元の起動設定、イメージ ID、ワークフローの ID・公開状態を控えます。Webhook の受付、定期実行、編集、ワーカーなどの書き込みを止め、実行中の処理が終わるのを待ちます。自動再作成にも注意してください。切替まで更新を止められない場合は、最後の更新後にバックアップと検証をやり直します。

- **暗号化キー**は変更せず、自動生成された `config` を含むディレクトリ全体を保全します。`N8N_ENCRYPTION_KEY` を外部から渡している場合は、復元時も同じシークレットを安全な方法で渡します。値を表示したり、コマンドやログに書いたりしないでください。元のキーがないと保存済み認証情報を復号できません。
- **外部 DB**（PostgreSQL など）を使う場合は、同じ時点の DB も専用のツールで別途バックアップします。別置きの SQLite、バイナリデータ、カスタムノードなども対象です。[n8n のバックアップ手順](https://docs.n8n.io/deploy/host-n8n/keep-n8n-running/backup-and-restore)も参照してください。

`data` は確認した実際のディレクトリに合わせ、末尾に `/` を付けません。退避先はコンテナ外のアクセス制限された場所に毎回新しく作り、バックアップを暗号化して保管してください。

```bash
data=/root/.n8n
backup=$(mktemp -d "$HOME/n8n-backup.XXXXXXXX")
echo "$backup"
```

### 停止してもコンテナとデータが残る場合

`autoRemove=false` で、停止時に消える領域（`tmpfs` など）を使っていないことを確認します。旧コンテナを正常停止し、他の書き込み元も停止した状態で次を実行します。停止済みのコンテナにも使えます。SQLite は WAL などの関連ファイルごとコピーします。

```bash
docker cp "$old:$data" "$backup/files"
```

### 停止すると消える場合（`--rm` など）

**コンテナを動かしたまま退避し、手順 3 の検証が済むまで停止しません。** 稼働中の SQLite ファイルをそのままコピーすると整合性が崩れるおそれがあります。

次は既定の `database.sqlite` を使い、コンテナの Node.js が [SQLite のオンラインバックアップ](https://nodejs.org/api/sqlite.html#sqlitebackupsourcedb-path-options)に対応している場合の例です。`/tmp` に十分な空き容量を確保します。DB 以外のファイルを複製し、元の WAL などを含めずに整合性の取れた DB を加え、ホストへ取り出します。

```bash
stage=$(docker exec "$old" mktemp -d /tmp/n8n.XXXXXXXX) &&
docker exec "$old" node --input-type=module -e '
  import { cpSync } from "node:fs";
  import { DatabaseSync, backup } from "node:sqlite";
  const [src, dst] = process.argv.slice(1);
  const file = src + "/database.sqlite";
  const db = new DatabaseSync(file, { readOnly: true });
  cpSync(src, dst, {
    recursive: true, verbatimSymlinks: true,
    filter: p => ![file, file + "-wal", file + "-shm", file + "-journal"].includes(p)
  });
  await backup(db, dst + "/database.sqlite");
  db.close();
' "$data" "$stage/files" &&
docker cp "$old:$stage/files" "$backup/files"
```

未対応のバージョンでは、[SQLite のバックアップ機能](https://www.sqlite.org/backup.html)を使えるツールで同様に退避してください。外部 DB の場合は DB のバックアップに加え、書き込みを止めた `.n8n` を `docker cp "$old:$data" "$backup/files"` で退避します。

## 3. 別のボリュームに復元して検証する

まず `$backup/files` の直下に必要な設定とデータが揃っていることを確認します。次の例はローカルの Docker で空のボリュームを作り、バックアップを読み取り専用でマウントして復元します。出力されるボリューム名を控えます。

```bash
dest=$(docker volume create) &&
docker run --rm --network none --entrypoint sh \
  --mount "type=bind,src=$backup/files,dst=/backup,readonly" \
  --mount "type=volume,src=$dest,dst=/restore,volume-nocopy" \
  "$image" -ec 'cp -a /backup/. /restore/' &&
echo "$dest"
```

検証には復元したコピーだけを使います。外部 DB なら別の DB に復元し、隔離したネットワークでその DB にだけ接続します。本番のキュー、外部ストレージ、Docker ソケットは接続しません。ポートを変えても定期実行は止まらないため、検証用の n8n サーバーやワーカーは起動しません。

**検証と切替後の本番で、実行ユーザー、`HOME`、保存先、読み書きの権限を揃えます。** 例えば `--user node`、`HOME=/home/node` で `N8N_USER_FOLDER` が未指定なら、そのユーザーが読み書きできるよう復元先の所有者と権限を整え、`/home/node/.n8n` にマウントします。

以下は root、`HOME=/root`、`N8N_USER_FOLDER` 未指定で、既定の SQLite と `config` のキーを使う場合です。元のイメージで [n8n CLI](https://docs.n8n.io/hosting/cli-commands/) を実行します。

```bash
docker run --rm --network none --entrypoint n8n \
  -v "$dest:/root/.n8n" "$image" list:workflow
```

ID と名前を照合し、想定したワークフローが揃っていることを確認します。次に、保存済み認証情報を再入力せず利用できることを確かめます。上の `list:workflow` を `execute --id=確認対象のID` に替えて、副作用のない手動ワークフローで結果を確認します。外部接続が必要な場合だけ、`--network none` を許可した読み取り専用の接続先にだけ到達できる隔離ネットワークに替えます。`execute` は実行結果を出力するため、秘密情報を出力する処理は使わないでください。

### ダミーの認証情報で練習する例

本番とは別の使い捨ての旧構成で、**バックアップ前に** 手動トリガーから HTTP Request で `http://127.0.0.1:18765/` に GET するワークフローを保存します。Header Auth を選び、名前が `X-Migration-Test`、値が `demo` のダミー認証情報を保存して指定します。

復元後にそのワークフローの ID で次を実行します。コンテナ内でヘッダーが一致した場合だけ HTTP 200 と `OK` が返れば成功です。実際の認証情報や業務用ワークフローは使いません。

```bash
id=確認対象のID
docker run --rm -i --network none --entrypoint sh \
  -v "$dest:/root/.n8n" "$image" -es "$id" <<'SH'
node -e '
  require("node:http").createServer((req, res) => {
    const ok = req.headers["x-migration-test"] === "demo";
    res.writeHead(ok ? 200 : 401);
    res.end(ok ? "OK" : "NG");
  }).listen(18765, "127.0.0.1")
' &
n8n execute --id="$1"
SH
```

## 4. 切り替えるか、元に戻す

**検証に成功したら**、次の順で切り替えます。

1. 検証時の変更が入らないよう、手順 3 の復元をもう一度行い、新しい本番用ボリュームを用意します。外部 DB も検証用とは分けます。
2. 起動設定に検証済みのユーザーと保存先を反映し、DB とキーの組み合わせを維持します。root、`HOME=/root`、`N8N_USER_FOLDER` 未指定の例では、`$dest` を本番用のボリューム名にして `-v "$dest:/root/.n8n"` を使います。
3. 旧側の自動再起動を無効にして停止し、新しい側だけを起動します。動作確認後に控えた公開状態、定期実行、Webhook の受付を戻します。

**データ不足や復号エラーがあれば**、切り替えずに保存先とキーを再確認します。切替後なら新しい側の受付と書き込みを止め、切替後の更新を別途保全して差分を確認します。新しい側を停止してから旧コンテナと元の保存先で再開します。`--rm` などで旧コンテナがなければ、保全済みのファイルと同時点の DB を別の空の領域に復元し、元のイメージ・設定・キーで再開します。

旧ボリュームとバックアップは復旧できることを確認するまで残します。

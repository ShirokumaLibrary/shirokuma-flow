# GitHub Actions パターン集

## 雛形のプレースホルダを置き換える

雛形（このスキルと `coding-cdk` の workflow）は `{...}` を含み、そのままでは動かない。各雛形のヘッダを正本として全件を置き換え、残っていないことを機械で確かめる（0 件になること）:

```bash
grep -rnE "\{[A-Z_]+\}" .github/workflows/
```

ディレクトリを再帰で見るのは、`*.yml` のような glob だと該当が無いときに終了コードが 2 になり、「出力が空＝残っていない」と読み違えるため。dev 経路を消した回も、dev を手動デプロイだけ残した回も、ヘッダと job のコメントに残る `{DEV_BRANCH}` を消す（残すと、正しく消したのにこの検査に当たり続ける）。

**「緑だから置換済み」とは言えない**。

| 置き換え漏れの箇所 | 起きること |
|---|---|
| `on.*.branches` のブランチ名 | 実在しないブランチ名として扱われ、workflow が 1 度も動かない（**沈黙**） |
| job の `if:` のブランチ名 | job が skip され、チェックは緑のまま（**沈黙**） |
| `{PACKAGE_MANAGER}` | YAML として不正になり、赤くなる |
| `{LOCK_FILE}`・`{NODE_VERSION}` | `setup-node` が失敗し、赤くなる |
| 信頼ポリシーの `sub`・ロールの ARN | AssumeRole か認証の step が失敗し、赤くなる |

「赤くなる」のは workflow が動いたときだけで、何も置き換えなかった回は `on.*.branches` も未置換なので沈黙の側に倒れる。赤くなる側の挙動も、GitHub Actions の上で走らせて確かめたものではない。だから、merge の後に該当 job の run が実際に作られたことを確かめる。

## OIDC 認証設定

job には `permissions` の `id-token: write` と `contents: read` を付け、`aws-actions/configure-aws-credentials` に `role-to-assume` と `aws-region` を渡す。PR へコメントを書く job（`coding-cdk` の雛形の `diff`）には `pull-requests: write` も要る（雛形には無いので足す）。AWS 側には、OIDC プロバイダー（URL `https://token.actions.githubusercontent.com`・対象 `sts.amazonaws.com`）と IAM ロールを人が作る（権限の変更なので、AI はコマンドとポリシーを示して渡す）。

### 信頼ポリシーの `sub`

**`sub` の形は job の書き方で変わる**（出典: https://docs.github.com/en/actions/reference/security/oidc 。2026-12 に照合）。

| job | `sub` |
|---|---|
| `environment:` を指定している | `repo:{ORG}/{REPO}:environment:{環境名}`（ブランチ名は入らない） |
| 指定が無く、`pull_request` で動いた | `repo:{ORG}/{REPO}:pull_request` |
| 指定が無く、push などで動いた | `repo:{ORG}/{REPO}:ref:refs/heads/{ブランチ名}` |

- 雛形の deploy の job はどれも `environment:` を持つので、信頼ポリシーには `environment:` の形を書く。**ブランチの形だけを並べると AssumeRole が拒否される**（`coding-cdk` の雛形のヘッダの例はブランチの形なので、`environment:` を持つ job のロールではこの表に合わせて書き換える）。
- **`coding-cdk` の雛形の `diff` job は `environment:` を持たない**。`sub` は PR で `pull_request`、開発ブランチへの push で `ref:` の形になり、deploy のロールでは拒否される（`deploy-dev` は `diff` を待つので dev へも出ない）。diff 用に**読み取りだけのロールを別に作り**、その 2 つの形だけを許し、ARN を別の名前のリポジトリ secret（例: `CDK_DIFF_ROLE_ARN`）に置いて `diff` の `role-to-assume` を差し替える。**deploy のロールの `sub` に `pull_request` を足さない**（PR から deploy のロールへ届く）。diff のロールの権限は、bootstrap が作る lookup ロール（`cdk-*-lookup-role-*`）への `sts:AssumeRole` に絞る。変更セットを作れない権限なので `cdk diff` に `--method=template`（受け付けない古い CLI では `--no-change-set`）を付ける（この権限と引数で `diff` が通ることの追試状況: `要確認（未追試）`）。
- **2026-07-15 より後に作った・名前を変えた・移管したリポジトリは、所有者とリポジトリの ID が入る形になる**（例: `repo:octo-org@123456/octo-repo@456789:ref:refs/heads/main`）。それより前のリポジトリは、切り替えを選ぶまで元の形のまま。`environment:` と組み合わせたときの形は出典に例が無いので、実際のトークンの `sub` で確かめる。
- `sub` は IAM の文字列で、`${{ }}` は評価されない。実際の値を書く。

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::{ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
          "token.actions.githubusercontent.com:sub": "repo:{ORG}/{REPO}:environment:production"
        }
      }
    }
  ]
}
```

絞り方の推奨順:

1. **環境ごとにロールを分け**、それぞれの `sub` をその環境だけに限る（本番のロールへ開発の経路から届かない）。`environment:` の形はブランチを縛らないので、GitHub Environments の側で production にデプロイできるブランチを `{MAIN_BRANCH}` に置いたブランチだけに限る（この制限が使えない構成は [deploy-strategies.md](deploy-strategies.md) の環境ごとの保護を参照）。
2. 1 つのロールを共有するなら、`StringEquals` に対象を配列で列挙する。
3. **使わない**: `StringLike` の `repo:{ORG}/{REPO}:ref:refs/heads/*` や `repo:{ORG}/{REPO}:*`（ブランチを push できる人・PR が、本番のデプロイロールへ届く）。対象が本当に決まらないときの最後の手段で、その回はロールの権限を絞り、人に確かめる。

## Secrets と Variables

- パスワードを含む接続文字列・ロールの ARN（アカウント ID を含む）は Secret、リージョンやレジストリ名は Variable に置く。
- 環境で違う秘密値は、リポジトリの Secret ではなく **GitHub Environments の secret** に置く（リポジトリに置くと、どの job からも読める）。GitHub Free の private リポジトリでは使えない。

## サードパーティ Action のピン留め

`uses:` はタグではなくコミット SHA で固定し、版をコメントで添える（タグは後から別の中身に書き換えられる）。雛形と例は読みやすさのためタグで書いてあるので、置く前に全件を直す。SHA は各 action のリリースで確かめ、例から写さない。更新は Dependabot / Renovate に任せられる。

```yaml
uses: actions/checkout@<40 桁の SHA>  # v4.2.2
```

## キャッシュ

`actions/setup-node` の `cache` と `cache-dependency-path`（ロックファイル）、Docker は `docker/build-push-action` の `cache-from: type=gha` / `cache-to: type=gha,mode=max` を使う。Node の版は `.nvmrc` / `.node-version` があればその値、無ければ LTS。

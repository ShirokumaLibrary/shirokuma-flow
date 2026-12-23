# CDK 設計パターン

## スタック分割設計

状態を持つもの（消えると困るもの）と、頻繁に入れ替えるものを分ける。標準は 3 分割で、依存は Network → Stateful → Stateless の一方向。

| スタック | 含むもの |
|---|---|
| Network | VPC・サブネット・セキュリティグループ・VPC エンドポイント |
| Stateful | RDS・ElastiCache・S3 |
| Stateless | ECS・Lambda・ALB |

### cdk-nextjs L3 を採る場合のスタック分割（縮退）

cdk-nextjs の construct は、ネットワーク（CloudFront・Lambda・ALB）とアプリ層とキャッシュ層（S3 + DynamoDB）を内側に持つ。だから Network と Stateless は construct に吸収され、分割は次の 2 つになる。

- `NextjsStack`: cdk-nextjs の construct。手書きの ECS / ALB / Lambda を重ねない。
- `StatefulStack`: **cdk-nextjs が作らない、アプリの RDS / ElastiCache など**。Web と同じスタックに置かない。

VPC を別に持つのは、RDS などを VPC の中に置くときだけ（そのときは Lambda を VPC にアタッチする。NAT は無条件に足さず、到達先ごとに VPC エンドポイントで足りるかを見る）。cdk-nextjs を採らない構成には、この縮退を当てない。

## L2/L3 コンストラクト選択設計

上から順に、要件に合う最初のものを使う。

1. **L3**（AWS Solutions Constructs・CDK Patterns・cdk-nextjs）: 構成が合致するとき。
2. **L2**: Props で要件を満たせるとき。
3. **L2 + escape hatch**: L2 の Props に無い設定が要るとき。
4. **L1**: 1〜3 で書けないときだけ。

設計には、コンストラクトごとにレベルと理由を書く。L1 を選ぶなら、L2 と escape hatch で足りない理由を書く。

## Props インターフェース設計

- 環境の差は Props で渡す（コードの中で環境変数を見て分岐しない）。
- 必須と任意を型で分ける。**削除保護・公開の有無・`RemovalPolicy` は必須にするか、prod で安全な側になる既定にする**。
- `string` ではなく `ec2.InstanceType` などの専用の型を使う。

## Aspects ガバナンス設計

要件があるときだけ設計する。タグ・暗号化・コストのどれを、どの範囲（App / Stack）に当て、違反を止めるか（`addError`）警告にするかを決める。既定は、タグは `Tags.of(stack).add` で付け、暗号化は検査の Aspect で prod だけ止める（ほかの環境は警告）、コストは使わせないインスタンスファミリーを止めてサイズ超過は警告にする。

## 設計に書くこと

- スタックの一覧（含むリソース・変更の頻度・依存先）
- コンストラクトのレベルと理由
- 主要な Props（環境で変わる値）
- スタック間の受け渡し（同じアプリの中は Props、ライフサイクルを分けるなら SSM / Secrets Manager の名前解決。CFN export は既定にしない）
- Aspects（当てる範囲と、違反したときの扱い）

## 確かめること

- [ ] 状態を持つリソースとアプリが別のスタックにある
- [ ] スタックの間に循環する依存が無い
- [ ] 本番の状態を持つリソースに、削除保護と `RETAIN` が付く設計になっている
- [ ] 環境の差が Props に集まっている
- [ ] 既存の L3 で足りるものを手で組んでいない
- [ ] ガバナンスの要件（タグ・暗号化）に当てる手段がある

# 環境別設定管理パターン

## どこに何を置くか

| 置き場 | 置くもの |
|------|------|
| `cdk.json` の context | 秘密でなく、環境に依らない設定（VPC の CIDR・AZ・feature flag） |
| Props（`bin/app.ts` の環境ごとの表から注入） | 環境で変わる設定（台数・インスタンスタイプ・環境名）と、スタック間で渡すリソース |
| SSM Parameter Store / Secrets Manager | 秘密値と、ライフサイクルを分けるスタックの間で名前解決する値 |

- 環境名は `--context env=<環境名>` で渡し、`bin/app.ts` の表に無い環境名は例外で止める（dev などの既定へ落とすと、打ち間違いが別の環境への deploy になる。雛形の `bin/app.ts` は型を cast するだけで照合しないので足す）。スタック名に環境名を入れる。
- account と region は `CDK_DEFAULT_ACCOUNT` / `CDK_DEFAULT_REGION` から取る。
- 同じ CDK アプリの中のスタック間は、公開プロパティを Props で渡す（雛形 `stack-structure.ts.template` の `NetworkStack` の `vpc`）。CFN export は使わない。

## SSM / Secrets Manager

```typescript
// 秘密でない値の書き込みと、デプロイ時に解決する読み取り
new ssm.StringParameter(this, 'ApiEndpoint', {
  parameterName: `/myapp/${props.environment}/api-endpoint`,
  stringValue: `https://api.${props.environment}.example.com`,
});
const apiEndpoint = ssm.StringParameter.valueForStringParameter(this, `/myapp/${props.environment}/api-endpoint`);

// 秘密値は名前で参照し、ECS の secrets で渡す（environment に平文で入れない）
const dbSecret = secretsmanager.Secret.fromSecretNameV2(this, 'DbSecret', `/myapp/${props.environment}/db-password`);
taskDefinition.addContainer('App', {
  image,
  secrets: { DB_PASSWORD: ecs.Secret.fromSecretsManager(dbSecret) },
});
```

SSM の SecureString は `StringParameter` で作れない（平文がテンプレートに残る）。値は CDK の外で入れ、`fromSecureStringParameterAttributes` で参照する。

## 環境別 RemovalPolicy

状態を持つリソースは、prod を `RETAIN`・`autoDeleteObjects: false`、非本番を `DESTROY` にする。環境の判定を外して prod に `DESTROY` を当てない（スタックの削除や置き換えでデータが消える）。

## 環境ごとの資源の有無を 1 つの表に書き、synth で止める

```typescript
// 全環境の表（資源の有無はここだけで決める）
export const envMatrix = {
  dev:  { natGateway: false, publicDb: false },
  prod: { natGateway: false, publicDb: false },
} as const;

// 危険な組み合わせは synth の時点で止める（props.config は envMatrix[props.environment] を渡したもの）
if (props.environment === 'prod' && props.config.publicDb) {
  throw new Error('prod で DB を公開する組み合わせは許可しない');
}

// テスト: 無いはずの資源が 0 件であることを確かめる（buildStack は envMatrix の値でスタックを作るテスト側の補助関数）
for (const env of Object.keys(envMatrix)) {
  Template.fromStack(buildStack(env)).resourceCountIs('AWS::EC2::NatGateway', 0);
}
```

- **何を防ぐか**: 環境ごとの分岐が各 construct に散ると、ある環境だけに資源が足された・消えたことにレビューで気づけない。表を 1 つにし、危険な組み合わせは synth の例外で止め、「無いはず」の資源はテストで 0 件と確かめる（有る側だけを確かめるテストは、余計な資源が足されても緑になる）。
- 追試状況: 実測（aws-cdk-lib 2.274.0。構築中の例外で synth が止まること・`resourceCountIs(..., 0)` が環境ごとに通ることを確認）。

## lookup を使わない方針なら context のキャッシュを追跡しない

`Vpc.fromLookup` などの lookup を使わず、ID を設定から渡す方針のときは、`cdk.context.json` を追跡せず（ignore し）、lookup の呼び出し（`fromLookup` など）がソースに無いことを検査（テストか lint の走査）で確かめる。

- **何を防ぐか**: lookup は合成のときに AWS アカウントへ問い合わせて結果を `cdk.context.json` に書く。追跡すると、誰かの手元のアカウントの値がキャッシュとして入り、別の環境の合成に紛れる。方針に反して lookup が足されると、合成がアカウントの資格を要するようになる。
- **「合成が通る」ことを、lookup が無いことの確かめにしない**: env（account・region）の無いスタックでは合成で例外になるが、env のあるスタックでは資格が無くても合成が通り、足りない context をマニフェストの `missing` に積む（ダミーの値で進む）。
- 追試状況: 実測（aws-cdk-lib 2.274.0。env 無しの `Vpc.fromLookup` は合成で例外・env ありでは `missing` に `vpc-provider` が積まれて合成が通ることを確認）。

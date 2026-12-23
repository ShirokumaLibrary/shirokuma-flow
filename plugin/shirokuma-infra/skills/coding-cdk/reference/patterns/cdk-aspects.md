# CDK Aspects ガバナンスパターン

Aspects で、スタックの中の全リソース（L2/L3 が作る L1 を含む）に組織の決まりを当てる。

## 何をどの強さで当てるか

| 決まり | 当て方 | 違反したとき |
|---|---|---|
| 必須タグ（`Project`・`Environment`・`ManagedBy`、要れば `Owner`・`CostCenter`） | Aspect を書かず `Tags.of(stack).add(key, value)`（子のリソースへ伝わる） | — |
| ストレージの暗号化（S3・RDS・EBS） | 検査の Aspect | prod は `addError`（synth / deploy を止める）、ほかの環境は警告 |
| コスト（使わせないインスタンスファミリー・最大サイズ） | 検査の Aspect | 禁止のファミリーは `addError`、サイズ超過は警告 |

## 書き方

例は RDS だけを見る。S3・EBS も同じ形で足す。

```typescript
import { Annotations, Aspects, IAspect } from 'aws-cdk-lib';
import * as rds from 'aws-cdk-lib/aws-rds';
import { IConstruct } from 'constructs';

export class EncryptionEnforcementAspect implements IAspect {
  constructor(private readonly errorOnViolation: boolean) {}

  visit(node: IConstruct): void {
    // Aurora は CfnDBCluster、単独の RDS は CfnDBInstance を見る（Aurora のインスタンス側には暗号化の値が出ない）
    const unencrypted =
      (node instanceof rds.CfnDBCluster && node.storageEncrypted !== true) ||
      (node instanceof rds.CfnDBInstance && !node.dbClusterIdentifier && node.storageEncrypted !== true);
    if (!unencrypted) return;

    const message = 'RDS のストレージ暗号化が無効です';
    if (this.errorOnViolation) Annotations.of(node).addError(message);
    else Annotations.of(node).addWarningV2('app:rds-unencrypted', message);
  }
}

// 当てる側（スタックを作る bin/app.ts など。stack と environment はそこにある値）
Aspects.of(stack).add(new EncryptionEnforcementAspect(environment === 'prod'));
```

- **検査は L1（`Cfn*`）で行う**。L2 の型だけを見ると、L3 や escape hatch が作ったリソースを見落とす。
- **当てる範囲は Stack 以上にする**（1 つの construct に当てると、後から足したリソースが検査から外れる）。`Stage` の境界は越えないので、`Stage` を使う構成ではその中のスタックに当てる。
- **実行順は登録順に頼らない**。同じ priority の Aspect の順は保証されない。直してから検査するなら `add(aspect, { priority })` に `AspectPriority.MUTATING` と `AspectPriority.READONLY` を渡す。
- 値がトークン（synth の時点で決まらない値）のときは判定できない。上の書き方は違反の側に倒れる。
- 違反が `cdk synth` の出力に `[Error at …]` / `[Warning at …]` で出ることを、わざと違反させて 1 度確かめる。

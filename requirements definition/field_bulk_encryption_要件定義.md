# Field Bulk Encryption（一括暗号化） – 要件定義（v1ドラフト）

## パッケージ概要

- 名称：**Field Bulk Encryption（一括暗号化）**
- 種別：**Second-Generation Package（2GP） / Unlocked / 名前空間あり**
- 目的：Salesforce UI 上で、対象オブジェクトのフィールド暗号化/解除を**一括実行**できる運用ツールを提供

---

## 背景

- Shield のフィールド暗号化は強力だが、**UI からは1項目ずつ**設定が必要で手間が大きい。
- 組織移行やセキュリティ強化のタイミングで、**多数のカスタム項目を短時間で暗号化**したい。
- 本パッケージは、**対象フィールドの収集→暗号化/解除→進捗・結果可視化**までを一画面で完結。

---

## 機能要件

1. **オブジェクト選択**
   - 検索（標準/カスタム、管理パッケージ含む）
2. **フィールド一覧表示**
   - 暗号化済/未済の状態表示
   - 暗号化可否・スキームに関する注意表示（不可理由の表示）
3. **一括操作**
   - 選択フィールドの**暗号化 / 暗号化解除**
   - スキーム選択（既定：**確率的暗号化（Probabilistic）**。Unique/External ID は **確定的暗号化（Deterministic）** 固定）
   - **暗号化実行前の確認ダイアログ**
     - 暗号化対象フィールド数と既暗号化フィールド数の表示
     - 暗号化可能フィールドの詳細一覧
     - 操作の実行/キャンセル選択
4. **実行・進捗管理**
   - 項目ごとに**待機中 → 実行中 → 成功/失敗**のステータス遷移
   - **途中停止（Pause）/ 再開（Resume）**
   - 画面を閉じても**バックグラウンド継続**
5. **権限/エラーハンドリング**
   - 起動時に必要権限をチェックし、**権限不足を警告**
   - 項目単位で**エラーメッセージ**を表示（原因のサマリ、対処ヒント）
6. **アクセス制御**
   - 権限セット付与ユーザのみアクセス可能
7. **API 実装**
   - 暗号化/解除は **Apex から Metadata API をコール**し、`CustomField` の暗号化属性を更新

---

## 非機能要件

- UI：**LWC**（1ページ完結、モーダル/トースト/通知含む）
- パッケージ：**2GP Unlocked（名前空間あり）**
- ログ/監査：処理結果をカスタムオブジェクトへ永続化、監査用にエクスポート（CSV）
- 大量処理：Queueable 連鎖/バッチ化により**スループット最適化**

---

## 設計ドラフト

### 画面（LWC）

- 左ペイン：オブジェクト検索
- 右ペイン：フィールド表（状態、可否、スキーム、結果/エラー、最終更新）
- ヘッダーツールバー：暗号化 / 解除 / 停止 / 再開 / CSV エクスポート
- **確認ダイアログ**：暗号化実行前の統計情報表示とフィールド詳細一覧
- 権限バナー：不足権限と対処リンクを表示
- 進捗更新：Platform Event 購読 or ポーリング

### サーバ（Apex サービス）

- **ジョブ管理**：`EncryptionJob__c`（親） / `EncryptionJobItem__c`（子）
- **実行フロー**：
  1. LWC からオブジェクト/フィールド/スキームの選択を受領
  2. `EncryptionJob__c` 作成 → `EncryptionJobItem__c` を一括作成
  3. ディスパッチャ（Queueable）が Item を小分けで処理
  4. 各 Item で `Metadata.DeployContainer` を構築 → `enqueueDeployment()`
  5. デプロイ結果をコールバックで JobItem に反映（成功/失敗、メッセージ）
  6. Platform Event でクライアントへ通知（なければポーリング）
  7. Pause/Resume は Job のフラグで**次キュー投入を制御**

### ステータス（案）

- **Job**：`Draft / Running / Paused / Completed / Failed / Canceled`
- **JobItem**：`Queued / InProgress / Succeeded / Failed / Skipped`

### スキーム/制約

- 既定は **確率的暗号化（Probabilistic）**
- **Unique / External ID** は **確定的暗号化（Deterministic）** 固定
- 暗号化不可タイプや制約がある項目は**非活性**＋理由表示

### データモデル（API 名：UpperCamel）

- `EncryptionJob__c`
  - `Status__c`（Picklist）
  - `RequestedBy__c`（Lookup(User)）
  - `TotalItems__c`（Number）
  - `Succeeded__c` / `Failed__c`（Number）
  - `StartedAt__c` / `EndedAt__c`（Datetime）
- `EncryptionJobItem__c`
  - `ParentJob__c`（MD）
  - `ObjectApiName__c`（Text）
  - `FieldApiName__c`（Text）
  - `Action__c`（Picklist: Encrypt/Decrypt）
  - `Scheme__c`（Picklist: 確率的暗号化（Probabilistic）/ 確定的暗号化（Deterministic））
  - `Status__c`（Picklist: Queued/InProgress/Succeeded/Failed/Skipped）
  - `ErrorMessage__c`（LongText）

### 権限/アクセス制御

- 権限セット：`FieldBulkEncryptionUser`
  - 本アプリのタブ/クラス/オブジェクト権限
  - 実運用では **Customize Application / Manage Encryption Keys** などのシステム権限が前提
- 初期表示時に不足権限を検出し、バナーで案内

### エラーハンドリング

- Metadata デプロイ失敗時：デプロイメッセージを `ErrorMessage__c` に保存
- バリデーション：
  - 非対応項目タイプ → 実行前にブロック
  - 既に暗号化済み → 解除以外はスキップ

---

## 後回し機能（Future Enhancement）

### UI/UX 改善
- **暗号化不可フィールドの視覚的表示**
  - グレーアウト表示による暗号化不可フィールドの識別
  - チェックボックス無効化（現在は選択後に自動除外で対応）



# Field Bulk Encryption Manager - UI Function Mapping

## 📱 画面ボタンとJS関数の対応図

```mermaid
graph TB
    subgraph "Field Bulk Encryption Manager"
        subgraph "Header Actions"
            B1[🔒 暗号化]
            B2[🔓 暗号化解除]
            B3[⏸️ 停止]
            B4[📥 CSVエクスポート]
        end
        
        subgraph "Left Pane - Object Selection"
            S1[� 検索ボックス]
            L1[🏢 Account<br/>取引先]
            L2[👤 Contact<br/>取引先責任者]
            L3[💰 Opportunity<br/>商談]
            L4[🔧 CustomObject__c<br/>カスタムオブジェクト]
        end
        
        subgraph "Right Pane - Field List"
            T1[📊 フィールドテーブル]
            T2[☑️ チェックボックス選択]
        end
    end
    
    subgraph "JavaScript Functions"
        F1[handleEncrypt]
        F2[handleDecrypt]
        F3[handlePause]
        F4[handleExport]
        F5[handleObjectSearch]
        F6[handleObjectSelect]
        F7[handleFieldSelection]
        F8[loadFieldsForObject]
        F9[prepareFieldData]
    end
    
    subgraph "State Management"
        ST1[objectSearchTerm]
        ST2[selectedObject]
        ST3[selectedFieldApiNames]
        ST4[fields]
        ST5[isJobRunning]
    end
    
    subgraph "Computed Properties"
        CP1[filteredObjects]
        CP2[isActionDisabled]
        CP3[isPauseDisabled]
        CP4[selectedFieldsCount]
    end
    
    %% Button to Function connections
    B1 --> F1
    B2 --> F2
    B3 --> F3
    B4 --> F4
    
    %% Left pane connections
    S1 --> F5
    L1 --> F6
    L2 --> F6
    L3 --> F6
    L4 --> F6
    
    %% Right pane connections
    T2 --> F7
    
    %% Function to State connections
    F5 --> ST1
    F6 --> ST2
    F6 --> F8
    F8 --> F9
    F9 --> ST4
    F7 --> ST3
    F1 --> ST5
    F2 --> ST5
    F3 --> ST5
    
    %% State to Computed connections
    ST1 --> CP1
    ST3 --> CP4
    CP4 --> CP2
    ST5 --> CP2
    ST5 --> CP3
    
    %% Computed to UI feedback
    CP1 --> L1
    CP1 --> L2
    CP1 --> L3
    CP1 --> L4
    CP2 --> B1
    CP2 --> B2
    CP3 --> B3
    CP4 --> T1
```

## 🔄 関数の処理フロー

### 1. オブジェクト検索・選択フロー
```mermaid
sequenceDiagram
    participant User
    participant Search as 🔍 検索ボックス
    participant Handler as handleObjectSearch
    participant Computed as filteredObjects
    participant ObjectList as 📋 オブジェクト一覧
    participant SelectHandler as handleObjectSelect
    participant LoadFields as loadFieldsForObject
    participant PrepareData as prepareFieldData
    participant State as fields
    
    User->>Search: 入力
    Search->>Handler: onchange
    Handler->>Computed: objectSearchTerm更新
    Computed->>ObjectList: 絞り込み表示
    
    User->>ObjectList: クリック
    ObjectList->>SelectHandler: onclick
    SelectHandler->>LoadFields: オブジェクト選択
    LoadFields->>PrepareData: データ取得
    PrepareData->>State: fields更新
```

### 2. フィールド選択・操作フロー
```mermaid
sequenceDiagram
    participant User
    participant Table as 📊 フィールドテーブル
    participant SelectHandler as handleFieldSelection
    participant State as selectedFieldApiNames
    participant Computed as isActionDisabled
    participant Button as 🔒 暗号化ボタン
    participant EncryptHandler as handleEncrypt
    participant Toast as showToast
    
    User->>Table: チェックボックス選択
    Table->>SelectHandler: onrowselection
    SelectHandler->>State: 選択配列更新
    State->>Computed: 選択数チェック
    Computed->>Button: disabled状態更新
    
    User->>Button: クリック
    Button->>EncryptHandler: onclick
    EncryptHandler->>Toast: 成功メッセージ
```

## 📋 関数詳細マッピング

| UI要素 | イベント | JS関数 | 処理内容 | 更新される状態 |
|--------|----------|--------|----------|----------------|
| 🔍 検索ボックス | `onchange` | `handleObjectSearch()` | 検索文字列を更新 | `objectSearchTerm` |
| 🏢 オブジェクト項目 | `onclick` | `handleObjectSelect()` | オブジェクト選択、フィールド読み込み | `selectedObject`, `fields` |
| ☑️ フィールドチェック | `onrowselection` | `handleFieldSelection()` | 選択フィールドを更新 | `selectedFieldApiNames` |
| 🔒 暗号化ボタン | `onclick` | `handleEncrypt()` | 暗号化処理を開始 | `isJobRunning` |
| 🔓 暗号化解除ボタン | `onclick` | `handleDecrypt()` | 暗号化解除処理を開始 | `isJobRunning` |
| ⏸️ 停止ボタン | `onclick` | `handlePause()` | ジョブを停止 | `isJobRunning` |
| 📥 エクスポートボタン | `onclick` | `handleExport()` | CSVエクスポート実行 | - |

## 🧮 計算プロパティ (Computed Properties)

```mermaid
graph LR
    subgraph "State Variables"
        S1[objectSearchTerm]
        S2[objects]
        S3[selectedFieldApiNames]
        S4[fields]
        S5[isJobRunning]
    end
    
    subgraph "Computed Properties"
        C1[filteredObjects]
        C2[selectedFieldsCount]
        C3[totalFieldsCount]
        C4[isActionDisabled]
        C5[isPauseDisabled]
        C6[showRowNumbers]
        C7[maxRowSelection]
    end
    
    subgraph "UI Components"
        U1[🔍 オブジェクト一覧]
        U2[📊 選択数表示]
        U3[📊 総数表示]
        U4[🔒 暗号化ボタン]
        U5[⏸️ 停止ボタン]
        U6[📊 テーブル行番号]
        U7[📊 最大選択数]
    end
    
    %% Dependencies
    S1 --> C1
    S2 --> C1
    S3 --> C2
    S4 --> C3
    S3 --> C4
    S5 --> C4
    S5 --> C5
    
    %% Static values
    C6 -.->|true| U6
    C7 -.->|1000| U7
    
    %% UI Bindings
    C1 --> U1
    C2 --> U2
    C3 --> U3
    C4 --> U4
    C5 --> U5
```

| プロパティ名 | 依存する状態 | 用途 |
|-------------|-------------|------|
| `filteredObjects` | `objectSearchTerm`, `objects` | 検索条件に基づくオブジェクト絞り込み |
| `selectedFieldsCount` | `selectedFieldApiNames` | 選択フィールド数の表示 |
| `totalFieldsCount` | `fields` | 総フィールド数の表示 |
| `isActionDisabled` | `selectedFieldsCount`, `isJobRunning` | アクションボタンの有効/無効制御 |
| `isPauseDisabled` | `isJobRunning` | 停止ボタンの有効/無効制御 |
| `showRowNumbers` | - | データテーブルの行番号表示 |
| `maxRowSelection` | - | データテーブルの最大選択数 |

## 🔄 状態管理アーキテクチャ

```mermaid
graph TD
    subgraph "User Interactions"
        UI1[🔍 検索入力]
        UI2[🏢 オブジェクト選択]
        UI3[☑️ フィールド選択]
        UI4[🔒 アクション実行]
    end
    
    subgraph "Event Handlers"
        EH1[handleObjectSearch]
        EH2[handleObjectSelect]
        EH3[handleFieldSelection]
        EH4[handleEncrypt/Decrypt]
    end
    
    subgraph "State Updates"
        ST1[@track objectSearchTerm]
        ST2[@track selectedObject]
        ST3[@track selectedFieldApiNames]
        ST4[@track isJobRunning]
        ST5[fields]
    end
    
    subgraph "Side Effects"
        SE1[loadFieldsForObject]
        SE2[prepareFieldData]
        SE3[showToast]
    end
    
    subgraph "Computed Properties"
        CP1[filteredObjects]
        CP2[isActionDisabled]
        CP3[selectedFieldsCount]
    end
    
    subgraph "UI Rendering"
        UR1[🔍 絞り込み表示]
        UR2[📊 テーブル更新]
        UR3[🔒 ボタン状態]
        UR4[📊 選択数表示]
    end
    
    %% Flow connections
    UI1 --> EH1 --> ST1
    UI2 --> EH2 --> ST2
    UI2 --> EH2 --> SE1 --> SE2 --> ST5
    UI3 --> EH3 --> ST3
    UI4 --> EH4 --> ST4
    EH4 --> SE3
    
    %% Computed dependencies
    ST1 --> CP1 --> UR1
    ST3 --> CP3 --> UR4
    ST3 --> CP2 --> UR3
    ST4 --> CP2
    ST5 --> UR2
```

### トラッキング対象の状態
```javascript
@track objectSearchTerm = '';           // 検索文字列
@track selectedObject = null;           // 選択中のオブジェクト
@track selectedFieldApiNames = [];      // 選択中のフィールドAPI名配列
@track showPermissionWarning = true;    // 権限警告表示フラグ
@track permissionWarningMessage = '';   // 権限警告メッセージ
@track isJobRunning = false;           // ジョブ実行中フラグ
```

### 非トラッキングの状態
```javascript
objects = MOCK_OBJECTS;    // オブジェクト一覧（静的）
fields = [];              // フィールド一覧（動的に更新）
fieldColumns = FIELD_COLUMNS; // テーブル列定義（静的）
```

## 🎯 今後の拡張ポイント

1. **Apex連携**: 仮データ → 実際のSalesforceメタデータ取得
2. **リアルタイム更新**: Platform Event購読によるステータス更新
3. **エラーハンドリング**: 詳細なエラーメッセージ表示
4. **権限チェック**: 動的な権限確認機能
5. **進捗表示**: ジョブ実行中のプログレスバー

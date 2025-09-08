import { LightningElement, track } from 'lwc';

// 仮データ：オブジェクト一覧
const MOCK_OBJECTS = [
    { apiName: 'Account', label: '取引先', iconName: 'standard:account', type: 'standard' },
    { apiName: 'Contact', label: '取引先責任者', iconName: 'standard:contact', type: 'standard' },
    { apiName: 'Opportunity', label: '商談', iconName: 'standard:opportunity', type: 'standard' },
    { apiName: 'Lead', label: 'リード', iconName: 'standard:lead', type: 'standard' },
    { apiName: 'Case', label: 'ケース', iconName: 'standard:case', type: 'standard' },
    { apiName: 'CustomObject1__c', label: 'カスタムオブジェクト1', iconName: 'standard:custom', type: 'custom' },
    { apiName: 'CustomObject2__c', label: 'カスタムオブジェクト2', iconName: 'standard:custom', type: 'custom' },
    { apiName: 'ManagedPackageObject__c', label: '管理パッケージオブジェクト', iconName: 'standard:apps', type: 'managed' }
];

// 仮データ：フィールド一覧（Accountオブジェクト用）
const MOCK_ACCOUNT_FIELDS = [
    {
        apiName: 'Name',
        label: '取引先名',
        type: 'Text',
        isEncrypted: false,
        canEncrypt: true,
        encryptionScheme: null,
        status: 'Ready',
        errorMessage: null,
        isUnique: false,
        isExternalId: false
    },
    {
        apiName: 'Phone',
        label: '電話',
        type: 'Phone',
        isEncrypted: false,
        canEncrypt: true,
        encryptionScheme: null,
        status: 'Ready',
        errorMessage: null,
        isUnique: false,
        isExternalId: false
    },
    {
        apiName: 'Website',
        label: 'ウェブサイト',
        type: 'Url',
        isEncrypted: false,
        canEncrypt: true,
        encryptionScheme: null,
        status: 'Ready',
        errorMessage: null,
        isUnique: false,
        isExternalId: false
    },
    {
        apiName: 'BillingStreet',
        label: '請求先住所',
        type: 'TextArea',
        isEncrypted: true,
        canEncrypt: true,
        encryptionScheme: 'Probabilistic',
        status: 'Encrypted',
        errorMessage: null,
        isUnique: false,
        isExternalId: false
    },
    {
        apiName: 'AnnualRevenue',
        label: '年間売上',
        type: 'Currency',
        isEncrypted: false,
        canEncrypt: false,
        encryptionScheme: null,
        status: 'Not Supported',
        errorMessage: '通貨項目は暗号化に対応していません',
        isUnique: false,
        isExternalId: false
    },
    {
        apiName: 'ExternalId__c',
        label: '外部ID',
        type: 'Text',
        isEncrypted: false,
        canEncrypt: true,
        encryptionScheme: null,
        status: 'Ready',
        errorMessage: null,
        isUnique: true,
        isExternalId: true
    },
    {
        apiName: 'SecretData__c',
        label: '機密データ',
        type: 'Text',
        isEncrypted: false,
        canEncrypt: true,
        encryptionScheme: null,
        status: 'Ready',
        errorMessage: null,
        isUnique: false,
        isExternalId: false
    }
];

const FIELD_COLUMNS = [
    {
        label: 'フィールド名',
        fieldName: 'label',
        type: 'text',
        sortable: true
    },
    {
        label: 'API名',
        fieldName: 'apiName',
        type: 'text',
        sortable: true
    },
    {
        label: 'データ型',
        fieldName: 'type',
        type: 'text'
    },
    {
        label: '暗号化状態',
        fieldName: 'encryptionStatus',
        type: 'text',
        cellAttributes: {
            class: { fieldName: 'statusClass' }
        }
    },
    {
        label: 'スキーム',
        fieldName: 'encryptionScheme',
        type: 'text'
    },
    {
        label: '制約',
        fieldName: 'constraints',
        type: 'text'
    },
    {
        label: 'ステータス',
        fieldName: 'status',
        type: 'text',
        cellAttributes: {
            class: { fieldName: 'statusClass' }
        }
    },
    {
        label: 'エラー/注意',
        fieldName: 'errorMessage',
        type: 'text',
        wrapText: true
    }
];

export default class FemHome extends LightningElement {
    @track objectSearchTerm = '';
    @track selectedObject = null;
    @track selectedFieldApiNames = [];
    @track showPermissionWarning = true;
    @track permissionWarningMessage = 'Customize Application権限が必要です。システム管理者にお問い合わせください。';
    @track isJobRunning = false;

    // プライベートプロパティ
    objects = MOCK_OBJECTS;
    fields = [];
    fieldColumns = FIELD_COLUMNS;

    // 計算プロパティ
    get filteredObjects() {
        if (!this.objectSearchTerm) {
            return this.objects.map(obj => ({
                ...obj,
                cssClass: this.getObjectCssClass(obj)
            }));
        }
        
        const searchTerm = this.objectSearchTerm.toLowerCase();
        return this.objects
            .filter(obj => 
                obj.label.toLowerCase().includes(searchTerm) ||
                obj.apiName.toLowerCase().includes(searchTerm)
            )
            .map(obj => ({
                ...obj,
                cssClass: this.getObjectCssClass(obj)
            }));
    }

    get selectedFieldsCount() {
        return this.selectedFieldApiNames.length;
    }

    get totalFieldsCount() {
        return this.fields.length;
    }

    get isActionDisabled() {
        return this.selectedFieldsCount === 0 || this.isJobRunning;
    }

    get isPauseDisabled() {
        return !this.isJobRunning;
    }

    get showRowNumbers() {
        return true;
    }

    get maxRowSelection() {
        return 1000;
    }

    // オブジェクトのCSSクラス取得
    getObjectCssClass(obj) {
        let baseClass = 'fem-object-item slds-p-around_small slds-border_bottom';
        if (this.selectedObject && this.selectedObject.apiName === obj.apiName) {
            baseClass += ' fem-object-selected';
        }
        return baseClass;
    }

    // イベントハンドラー
    handleObjectSearch(event) {
        this.objectSearchTerm = event.target.value;
    }

    handleObjectSelect(event) {
        const objectApiName = event.currentTarget.dataset.object;
        const selectedObj = this.objects.find(obj => obj.apiName === objectApiName);
        
        if (selectedObj) {
            this.selectedObject = selectedObj;
            this.loadFieldsForObject(objectApiName);
            this.selectedFieldApiNames = []; // 選択をクリア
        }
    }

    handleFieldSelection(event) {
        this.selectedFieldApiNames = event.detail.selectedRows.map(row => row.apiName);
    }

    handleEncrypt() {
        if (this.selectedFieldsCount > 0) {
            console.log('暗号化対象フィールド:', this.selectedFieldApiNames);
            // TODO: 暗号化処理の実装
            this.showToast('暗号化処理を開始しました', 'success');
        }
    }

    handleDecrypt() {
        if (this.selectedFieldsCount > 0) {
            console.log('暗号化解除対象フィールド:', this.selectedFieldApiNames);
            // TODO: 暗号化解除処理の実装
            this.showToast('暗号化解除処理を開始しました', 'success');
        }
    }

    handlePause() {
        console.log('処理を停止します');
        this.isJobRunning = false;
        // TODO: ジョブ停止処理の実装
        this.showToast('処理を停止しました', 'warning');
    }

    handleExport() {
        console.log('CSVエクスポートを実行します');
        // TODO: CSVエクスポート処理の実装
        this.showToast('CSVエクスポートを開始しました', 'info');
    }

    // フィールドデータ読み込み（仮実装）
    loadFieldsForObject(objectApiName) {
        // 実際の実装では、Apexメソッドを呼び出してフィールド情報を取得
        if (objectApiName === 'Account') {
            this.fields = this.prepareFieldData(MOCK_ACCOUNT_FIELDS);
        } else {
            // 他のオブジェクトの場合は空配列（実装時に追加）
            this.fields = [];
        }
    }

    // フィールドデータの整形
    prepareFieldData(rawFields) {
        return rawFields.map(field => {
            let encryptionStatus = field.isEncrypted ? '暗号化済み' : '未暗号化';
            let statusClass = '';
            let constraints = [];

            // ステータスに応じたスタイリング
            if (field.isEncrypted) {
                statusClass = 'slds-text-color_success';
            } else if (field.canEncrypt) {
                statusClass = 'slds-text-color_default';
            } else {
                statusClass = 'slds-text-color_error';
                encryptionStatus = '暗号化不可';
            }

            // 制約情報
            if (field.isUnique) constraints.push('Unique');
            if (field.isExternalId) constraints.push('外部ID');

            return {
                ...field,
                encryptionStatus,
                statusClass,
                constraints: constraints.join(', '),
                // 確定的暗号化が必要な場合の自動判定
                recommendedScheme: (field.isUnique || field.isExternalId) ? 'Deterministic' : 'Probabilistic'
            };
        });
    }

    // トースト表示用ヘルパー
    showToast(message, variant = 'info') {
        // 実際の実装ではlightning/platformShowToastEventを使用
        console.log(`${variant.toUpperCase()}: ${message}`);
    }
}
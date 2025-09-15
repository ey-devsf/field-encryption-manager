import { LightningElement, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getAccessibleObjects from '@salesforce/apex/FemMetadataService.getAccessibleObjects';
import getObjectFields from '@salesforce/apex/FemMetadataService.getObjectFields';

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
    @track isLoadingObjects = true;
    @track isLoadingFields = false;
    @track objectError = null;
    @track fieldError = null;
    @track showEncryptionConfirmDialog = false;

    // プライベートプロパティ
    objects = [];
    fields = [];
    fieldColumns = FIELD_COLUMNS;

    // オブジェクト一覧を取得
    @wire(getAccessibleObjects)
    wiredObjects({ error, data }) {
        this.isLoadingObjects = false;
        if (data) {
            this.objects = data;
            this.objectError = null;
        } else if (error) {
            this.objectError = error;
            this.objects = [];
            console.error('Error loading objects:', error);
            this.showToast('オブジェクト情報の取得に失敗しました', 'error');
        }
    }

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
        return this.selectedFieldsCount === 0 || this.isJobRunning || this.isLoadingFields;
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

    get hasObjects() {
        return this.objects && this.objects.length > 0;
    }

    get hasObjectError() {
        return this.objectError !== null;
    }

    get hasFieldError() {
        return this.fieldError !== null;
    }

    // 暗号化確認ダイアログ用の計算プロパティ
    get selectedFields() {
        return this.fields.filter(field => 
            this.selectedFieldApiNames.includes(field.apiName)
        );
    }

    get encryptableFieldsList() {
        return this.selectedFields.filter(field => 
            field.canEncrypt && !field.isEncrypted
        );
    }

    get encryptableFieldsCount() {
        return this.encryptableFieldsList.length;
    }

    get alreadyEncryptedCount() {
        return this.selectedFields.filter(field => field.isEncrypted).length;
    }

    get hasEncryptableFields() {
        return this.encryptableFieldsCount > 0;
    }

    get hasNoEncryptableFields() {
        return this.encryptableFieldsCount === 0;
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
        // 選択された行から暗号化可能なフィールドのみをフィルタリング
        const validSelectedRows = event.detail.selectedRows.filter(row => row.canEncrypt);
        this.selectedFieldApiNames = validSelectedRows.map(row => row.apiName);
        
        // 暗号化不可フィールドが選択された場合の警告
        const invalidCount = event.detail.selectedRows.length - validSelectedRows.length;
        if (invalidCount > 0) {
            this.showToast(`${invalidCount}個の暗号化不可の項目は選択から除外しました。`, 'warning');
        }
    }

    // フィールドデータ読み込み（Apex呼び出し）
    loadFieldsForObject(objectApiName) {
        this.isLoadingFields = true;
        this.fieldError = null;
        this.fields = [];
        
        getObjectFields({ objectApiName: objectApiName })
            .then(result => {
                this.fields = this.prepareFieldData(result);
                this.isLoadingFields = false;
            })
            .catch(error => {
                this.fieldError = error;
                this.fields = [];
                this.isLoadingFields = false;
                console.error('Error loading fields:', error);
                this.showToast('フィールド情報の取得に失敗しました', 'error');
            });
    }

    handleEncrypt() {
        if (this.selectedFieldsCount > 0) {
            // 確認ダイアログを表示
            this.showEncryptionConfirmDialog = true;
        } else {
            this.showToast('暗号化対象のフィールドを選択してください', 'warning');
        }
    }

    handleCancelEncryption() {
        this.showEncryptionConfirmDialog = false;
    }

    handleConfirmEncryption() {
        this.showEncryptionConfirmDialog = false;
        
        // 暗号化可能なフィールドのみを処理対象とする
        const encryptableFields = this.encryptableFieldsList;
        
        if (encryptableFields.length > 0) {
            console.log('暗号化開始 - 対象フィールド:', encryptableFields.map(f => f.apiName));
            // TODO: 実際の暗号化処理を呼び出し
            this.showToast(`${encryptableFields.length}個のフィールドの暗号化を開始しました`, 'success');
            this.isJobRunning = true;
        } else {
            this.showToast('暗号化可能なフィールドがありません', 'warning');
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
        const event = new ShowToastEvent({
            title: variant === 'error' ? 'エラー' : variant === 'success' ? '成功' : '情報',
            message: message,
            variant: variant
        });
        this.dispatchEvent(event);
    }
}
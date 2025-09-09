/**
 * @description Field Encryption Manager用のメタデータサービスクラス
 * オブジェクトとフィールドの情報を取得する
 */
public with sharing class FemMetadataService {
    
    /**
     * @description オブジェクト情報のラッパークラス
     */
    public class ObjectInfo {
        @AuraEnabled public String apiName { get; set; }
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public String iconName { get; set; }
        @AuraEnabled public String type { get; set; }
        @AuraEnabled public Boolean isCustom { get; set; }
        @AuraEnabled public String namespacePrefix { get; set; }
        
        public ObjectInfo(String apiName, String label, String iconName, String type, Boolean isCustom, String namespacePrefix) {
            this.apiName = apiName;
            this.label = label;
            this.iconName = iconName;
            this.type = type;
            this.isCustom = isCustom;
            this.namespacePrefix = namespacePrefix;
        }
    }
    
    /**
     * @description フィールド情報のラッパークラス
     */
    public class FieldInfo {
        @AuraEnabled public String apiName { get; set; }
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public String type { get; set; }
        @AuraEnabled public Boolean isEncrypted { get; set; }
        @AuraEnabled public Boolean canEncrypt { get; set; }
        @AuraEnabled public String encryptionScheme { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public String errorMessage { get; set; }
        @AuraEnabled public Boolean isUnique { get; set; }
        @AuraEnabled public Boolean isExternalId { get; set; }
        @AuraEnabled public Boolean isCustom { get; set; }
        @AuraEnabled public Integer length { get; set; }
        
        public FieldInfo() {
            this.isEncrypted = false;
            this.canEncrypt = false;
            this.status = 'Ready';
            this.isUnique = false;
            this.isExternalId = false;
            this.isCustom = false;
        }
    }
    
    /**
     * @description 暗号化に対応していないフィールドタイプ
     */
    private static final Set<DisplayType> UNSUPPORTED_FIELD_TYPES = new Set<DisplayType>{
        DisplayType.CURRENCY,
        DisplayType.DOUBLE,
        DisplayType.INTEGER,
        DisplayType.PERCENT,
        DisplayType.BOOLEAN,
        DisplayType.DATE,
        DisplayType.DATETIME,
        DisplayType.TIME,
        DisplayType.REFERENCE,
        DisplayType.PICKLIST,
        DisplayType.MULTIPICKLIST,
        DisplayType.ID,
        DisplayType.BASE64
    };
    
    /**
     * @description アクセス可能なオブジェクト一覧を取得
     * @return オブジェクト情報のリスト
     */
    @AuraEnabled(cacheable=true)
    public static List<ObjectInfo> getAccessibleObjects() {
        List<ObjectInfo> objectList = new List<ObjectInfo>();
        
        try {
            // 全オブジェクトの情報を取得
            Map<String, Schema.SObjectType> globalDescribe = Schema.getGlobalDescribe();
            
            for (String objectName : globalDescribe.keySet()) {
                Schema.SObjectType sObjectType = globalDescribe.get(objectName);
                Schema.DescribeSObjectResult describe = sObjectType.getDescribe();
                
                // アクセス権限チェック
                if (!describe.isAccessible() || !describe.isUpdateable()) {
                    continue;
                }
                
                // システムオブジェクトを除外
                if (isSystemObject(describe)) {
                    continue;
                }
                
                // ビジネス関連オブジェクトのみを表示
                if (!isBusinessRelevantObject(describe)) {
                    continue;
                }
                
                // オブジェクト情報を作成
                ObjectInfo objInfo = createObjectInfo(describe);
                if (objInfo != null) {
                    objectList.add(objInfo);
                }
            }
            
            // ラベル順でソート
            objectList.sort(new ObjectInfoComparator());
            
        } catch (Exception e) {
            System.debug('Error in getAccessibleObjects: ' + e.getMessage());
            throw new AuraHandledException('オブジェクト情報の取得に失敗しました: ' + e.getMessage());
        }
        
        return objectList;
    }
    
    /**
     * @description 指定オブジェクトのフィールド一覧を取得
     * @param objectApiName オブジェクトAPI名
     * @return フィールド情報のリスト
     */
    @AuraEnabled
    public static List<FieldInfo> getObjectFields(String objectApiName) {
        List<FieldInfo> fieldList = new List<FieldInfo>();
        
        try {
            // オブジェクトの詳細情報を取得
            Schema.SObjectType sObjectType = Schema.getGlobalDescribe().get(objectApiName);
            if (sObjectType == null) {
                throw new AuraHandledException('指定されたオブジェクトが見つかりません: ' + objectApiName);
            }
            
            Schema.DescribeSObjectResult describe = sObjectType.getDescribe();
            Map<String, Schema.SObjectField> fieldsMap = describe.fields.getMap();
            
            for (String fieldName : fieldsMap.keySet()) {
                Schema.SObjectField field = fieldsMap.get(fieldName);
                Schema.DescribeFieldResult fieldDescribe = field.getDescribe();
                
                // アクセス権限チェック
                if (!fieldDescribe.isAccessible()) {
                    continue;
                }
                
                // システムフィールドを除外（一部例外あり）
                if (isSystemField(fieldDescribe)) {
                    continue;
                }
                
                // フィールド情報を作成
                FieldInfo fieldInfo = createFieldInfo(fieldDescribe);
                if (fieldInfo != null) {
                    fieldList.add(fieldInfo);
                }
            }
            
            // ラベル順でソート
            fieldList.sort(new FieldInfoComparator());
            
        } catch (Exception e) {
            System.debug('Error in getObjectFields: ' + e.getMessage());
            throw new AuraHandledException('フィールド情報の取得に失敗しました: ' + e.getMessage());
        }
        
        return fieldList;
    }
    
    /**
     * @description ObjectInfoを作成
     */
    private static ObjectInfo createObjectInfo(Schema.DescribeSObjectResult describe) {
        String apiName = describe.getName();
        String label = describe.getLabel();
        String iconName = getObjectIconName(describe);
        String type = getObjectType(describe);
        Boolean isCustom = describe.isCustom();
        String namespacePrefix = describe.getSObjectType().getDescribe().getName().contains('__') 
            ? describe.getSObjectType().getDescribe().getName().substringBefore('__') : null;
        
        return new ObjectInfo(apiName, label, iconName, type, isCustom, namespacePrefix);
    }
    
    /**
     * @description FieldInfoを作成
     */
    private static FieldInfo createFieldInfo(Schema.DescribeFieldResult fieldDescribe) {
        FieldInfo fieldInfo = new FieldInfo();
        
        fieldInfo.apiName = fieldDescribe.getName();
        fieldInfo.label = fieldDescribe.getLabel();
        fieldInfo.type = String.valueOf(fieldDescribe.getType());
        fieldInfo.isCustom = fieldDescribe.isCustom();
        fieldInfo.length = fieldDescribe.getLength();
        fieldInfo.isUnique = fieldDescribe.isUnique();
        fieldInfo.isExternalId = fieldDescribe.isExternalId();
        
        // 暗号化対応チェック
        checkEncryptionSupport(fieldInfo, fieldDescribe);
        
        return fieldInfo;
    }
    
    /**
     * @description 暗号化対応チェック
     */
    private static void checkEncryptionSupport(FieldInfo fieldInfo, Schema.DescribeFieldResult fieldDescribe) {
        DisplayType fieldType = fieldDescribe.getType();
        
        // 暗号化済みかチェック
        fieldInfo.isEncrypted = fieldDescribe.isEncrypted();
        
        // 暗号化可能かチェック
        if (UNSUPPORTED_FIELD_TYPES.contains(fieldType)) {
            fieldInfo.canEncrypt = false;
            fieldInfo.status = 'Not Supported';
            fieldInfo.errorMessage = getUnsupportedFieldMessage(fieldType);
        } else if (fieldDescribe.isCalculated()) {
            fieldInfo.canEncrypt = false;
            fieldInfo.status = 'Not Supported';
            fieldInfo.errorMessage = '計算項目は暗号化できません';
        } else if (fieldDescribe.isAutoNumber()) {
            fieldInfo.canEncrypt = false;
            fieldInfo.status = 'Not Supported';
            fieldInfo.errorMessage = '自動番号項目は暗号化できません';
        } else if (!fieldDescribe.isUpdateable()) {
            fieldInfo.canEncrypt = false;
            fieldInfo.status = 'Not Supported';
            fieldInfo.errorMessage = '更新不可項目は暗号化できません';
        } else {
            fieldInfo.canEncrypt = true;
            fieldInfo.status = fieldInfo.isEncrypted ? 'Encrypted' : 'Ready';
        }
        
        // 暗号化スキーム設定
        if (fieldInfo.isEncrypted) {
            // 実際のスキームを取得（仮実装）
            fieldInfo.encryptionScheme = 'Probabilistic'; // TODO: 実際のスキーム取得
        }
    }
    
    /**
     * @description オブジェクトアイコン名を取得
     */
    private static String getObjectIconName(Schema.DescribeSObjectResult describe) {
        String objectName = describe.getName().toLowerCase();
        
        // 標準オブジェクトのアイコンマッピング
        if (objectName == 'account') return 'standard:account';
        if (objectName == 'contact') return 'standard:contact';
        if (objectName == 'opportunity') return 'standard:opportunity';
        if (objectName == 'lead') return 'standard:lead';
        if (objectName == 'case') return 'standard:case';
        if (objectName == 'task') return 'standard:task';
        if (objectName == 'event') return 'standard:event';
        if (objectName == 'user') return 'standard:user';
        
        // カスタムオブジェクト
        if (describe.isCustom()) {
            return 'standard:custom';
        }
        
        // 管理パッケージオブジェクト
        if (objectName.contains('__')) {
            return 'standard:apps';
        }
        
        return 'standard:default';
    }
    
    /**
     * @description オブジェクトタイプを取得
     */
    private static String getObjectType(Schema.DescribeSObjectResult describe) {
        if (describe.isCustom()) {
            // 名前空間があるかチェック
            String objectName = describe.getName();
            if (objectName.contains('__') && !objectName.endsWith('__c')) {
                return 'managed';
            }
            return 'custom';
        }
        return 'standard';
    }
    
    /**
     * @description システムオブジェクトかチェック
     */
    private static Boolean isSystemObject(Schema.DescribeSObjectResult describe) {
        String objectName = describe.getName().toLowerCase();
        
        // 除外したいシステムオブジェクトの包括的なリスト
        Set<String> systemObjects = new Set<String>{
            // 履歴・アクティビティ関連
            'activityhistory', 'openactivity', 'noteandattachment',
            'emailmessage', 'emailmessagerelation', 'emailtemplate',
            'task', 'event', 'calendarevent',
            
            // 共有・権限関連
            'combinedsharingreason', 'objectpermissions', 'fieldpermissions',
            'permissionset', 'permissionsetassignment', 'userrole', 'group',
            'groupmember', 'queuesobject',
            
            // メタデータ・設定関連
            'datatype', 'recordtype', 'businessprocess', 'businesshours',
            'holiday', 'organization', 'profile', 'userpreference',
            'apex', 'apexclass', 'apextrigger', 'apexcomponent', 'apexpage',
            'staticresource', 'document', 'folder',
            
            // ワークフロー・プロセス関連
            'workflow', 'workflowrule', 'workflowaction', 'workflowfieldupdateaction',
            'processinstance', 'processinstancestep', 'processinstanceworkitem',
            'flowinterview', 'flowdefinition', 'flowversion',
            
            // レポート・ダッシュボード関連
            'report', 'dashboard', 'dashboardcomponent', 'analytics',
            
            // システム監査・ログ関連
            'setupaudittrail', 'loginhistory', 'loginip', 'logingeography',
            'asyncapexjob', 'apexlog', 'cronJobDetail', 'cronjobdetail',
            
            // Chatter関連
            'feeditem', 'feedcomment', 'entitysubscription', 'userprofilefeed',
            'chatteractivity', 'collaborationgroup', 'collaborationgroupmember',
            
            // ナレッジ・コンテンツ関連
            'knowledgearticle', 'idea', 'vote', 'contentversion', 'contentdocument',
            
            // その他のシステムオブジェクト
            'duplicate', 'duplicaterecordset', 'duplicaterecorditem',
            'dataassessmentfieldmetric', 'dataassessmentmetric',
            'listview', 'recentlyviewed', 'aggregateresult',
            'attachedcontentdocument', 'contentdistribution',
            'externalstring', 'name', 'address'
        };
        
        // システムオブジェクトのチェック
        if (systemObjects.contains(objectName)) {
            return true;
        }
        
        // パターンマッチによる除外
        // History, Share, Feed で終わるオブジェクト
        if (objectName.endsWith('history') || 
            objectName.endsWith('share') || 
            objectName.endsWith('feed') ||
            objectName.endsWith('__history') ||
            objectName.endsWith('__share') ||
            objectName.endsWith('__feed')) {
            return true;
        }
        
        // Tag, Event で終わるオブジェクト（一部例外あり）
        if (objectName.endsWith('tag') || 
            (objectName.endsWith('event') && !objectName.equals('event'))) {
            return true;
        }
        
        // システムプレフィックスを持つオブジェクト
        if (objectName.startsWith('setup') ||
            objectName.startsWith('user') ||
            objectName.startsWith('login') ||
            objectName.startsWith('apex') ||
            objectName.startsWith('flow') ||
            objectName.startsWith('dashboard') ||
            objectName.startsWith('report') ||
            objectName.startsWith('content') ||
            objectName.startsWith('chatter') ||
            objectName.startsWith('collaboration') ||
            objectName.startsWith('knowledge') ||
            objectName.startsWith('process') ||
            objectName.startsWith('workflow')) {
            return true;
        }
        
        // その他の条件
        // 更新不可オブジェクト（ビューなど）
        if (!describe.isCreateable() && !describe.isUpdateable() && !describe.isDeletable()) {
            return true;
        }
        
        // Labelが空の場合のみ除外（システムオブジェクトの特徴）
        String label = describe.getLabel();
        if (String.isBlank(label)) {
            return true;
        }
        
        return false;
    }
    
    /**
     * @description ビジネス関連オブジェクトかチェック
     */
    private static Boolean isBusinessRelevantObject(Schema.DescribeSObjectResult describe) {
        String objectName = describe.getName().toLowerCase();
        
        // 主要な標準ビジネスオブジェクト（必ず表示する）
        Set<String> businessObjects = new Set<String>{
            'account', 'contact', 'lead', 'opportunity', 'case', 'solution',
            'campaign', 'campaignmember', 'product2', 'pricebook2', 'pricebookentry',
            'quote', 'quotelineitem', 'order', 'orderitem', 'contract',
            'asset', 'entitlement', 'servicecontract', 'workorder', 'workorderlineitem',
            'invoice', 'payment', 'refund'
        };
        
        // 明示的なビジネスオブジェクト
        if (businessObjects.contains(objectName)) {
            return true;
        }
        
        // カスタムオブジェクト（__c で終わる）
        if (describe.isCustom() && objectName.endsWith('__c')) {
            return true;
        }
        
        // 管理パッケージのオブジェクト（名前空間付き）
        if (objectName.contains('__') && !objectName.endsWith('__c') && describe.isCustom()) {
            return true;
        }
        
        // 標準オブジェクトで作成可能かつ検索可能なもの
        if (!describe.isCustom() && describe.isCreateable() && describe.isSearchable()) {
            String label = describe.getLabel();
            // ラベルがあり、明らかにビジネス用途のオブジェクト
            if (String.isNotBlank(label) && !label.equals(describe.getName())) {
                return true;
            }
        }
        
        // カスタム設定やカスタムメタデータタイプも含める
        if (describe.isCustom() && (objectName.endsWith('__mdt') || objectName.endsWith('__c'))) {
            return true;
        }
        
        return false;
    }
    
    /**
     * @description システムフィールドかチェック
     */
    private static Boolean isSystemField(Schema.DescribeFieldResult fieldDescribe) {
        String fieldName = fieldDescribe.getName().toLowerCase();
        
        // 除外したいシステムフィールド
        Set<String> systemFields = new Set<String>{
            'id', 'isdeleted', 'createddate', 'createdbyid', 'lastmodifieddate', 
            'lastmodifiedbyid', 'systemmodstamp', 'lastactivitydate', 'lastreferenceddate', 
            'lastvieweddate', 'ownerid'
        };
        
        return systemFields.contains(fieldName);
    }
    
    /**
     * @description 非対応フィールドのメッセージを取得
     */
    private static String getUnsupportedFieldMessage(DisplayType fieldType) {
        switch on fieldType {
            when CURRENCY { return '通貨項目は暗号化に対応していません'; }
            when DOUBLE, INTEGER, PERCENT { return '数値項目は暗号化に対応していません'; }
            when BOOLEAN { return 'チェックボックス項目は暗号化に対応していません'; }
            when DATE, DATETIME, TIME { return '日付・時刻項目は暗号化に対応していません'; }
            when REFERENCE { return '参照項目は暗号化に対応していません'; }
            when PICKLIST, MULTIPICKLIST { return '選択リスト項目は暗号化に対応していません'; }
            when else { return 'このフィールドタイプは暗号化に対応していません'; }
        }
    }
    
    /**
     * @description ObjectInfo用のコンパレータ
     */
    public class ObjectInfoComparator implements Comparator<ObjectInfo> {
        public Integer compare(ObjectInfo obj1, ObjectInfo obj2) {
            return obj1.label.compareTo(obj2.label);
        }
    }
    
    /**
     * @description FieldInfo用のコンパレータ
     */
    public class FieldInfoComparator implements Comparator<FieldInfo> {
        public Integer compare(FieldInfo field1, FieldInfo field2) {
            return field1.label.compareTo(field2.label);
        }
    }
}

/**
 * @description フィールド暗号化処理のサービスクラス
 * MetadataServiceを使用してフィールドの暗号化/解除を実行
 */
public with sharing class FemEncryptionService {
    
    /**
     * @description LWCから呼び出される暗号化ジョブ開始メソッド
     * @param objectApiName オブジェクトAPI名
     * @param fieldApiNames フィールドAPI名のリスト
     * @param action 実行するアクション（Encrypt/Decrypt）
     * @return 作成されたジョブのID
     */
    @AuraEnabled
    public static Id startEncryptionJobFromLwc(String objectApiName, List<String> fieldApiNames, String action) {
        try {
            EncryptionJobRequest jobRequest = new EncryptionJobRequest();
            
            for (String fieldApiName : fieldApiNames) {
                EncryptionJobItemRequest item = new EncryptionJobItemRequest();
                item.objectApiName = objectApiName;
                item.fieldApiName = fieldApiName;
                item.action = action;
                
                // スキームの自動判定（後でフィールド情報を元に決定）
                item.scheme = 'Probabilistic'; // デフォルト
                
                jobRequest.items.add(item);
            }
            
            return startEncryptionJob(jobRequest);
            
        } catch (Exception e) {
            throw new AuraHandledException('暗号化ジョブの開始に失敗しました: ' + e.getMessage());
        }
    }
    
    /**
     * @description ジョブの進捗状況を取得
     * @param jobId ジョブID
     * @return ジョブの進捗情報
     */
    @AuraEnabled
    public static JobProgressInfo getJobProgress(Id jobId) {
        try {
            fem__EncryptionJob__c job = [
                SELECT Id, fem__Status__c, fem__TotalItems__c, fem__Succeeded__c, 
                       fem__Failed__c, fem__StartedAt__c, fem__EndedAt__c
                FROM fem__EncryptionJob__c 
                WHERE Id = :jobId
                LIMIT 1
            ];
            
            JobProgressInfo progress = new JobProgressInfo();
            progress.jobId = job.Id;
            progress.status = job.fem__Status__c;
            progress.totalItems = Integer.valueOf(job.fem__TotalItems__c);
            progress.succeededItems = Integer.valueOf(job.fem__Succeeded__c != null ? job.fem__Succeeded__c : 0);
            progress.failedItems = Integer.valueOf(job.fem__Failed__c != null ? job.fem__Failed__c : 0);
            progress.startedAt = job.fem__StartedAt__c;
            progress.endedAt = job.fem__EndedAt__c;
            
            return progress;
            
        } catch (Exception e) {
            throw new AuraHandledException('ジョブ進捗の取得に失敗しました: ' + e.getMessage());
        }
    }
    
    /**
     * @description 暗号化ジョブを開始（内部メソッド）
     * @param jobRequest 暗号化ジョブのリクエスト情報
     * @return 作成されたジョブのID
     */
    public static Id startEncryptionJob(EncryptionJobRequest jobRequest) {
        // 1. EncryptionJobレコードを作成
        fem__EncryptionJob__c job = new fem__EncryptionJob__c(
            fem__Status__c = 'Running',
            fem__RequestedBy__c = UserInfo.getUserId(),
            fem__TotalItems__c = jobRequest.items.size(),
            fem__Succeeded__c = 0,
            fem__Failed__c = 0,
            fem__StartedAt__c = Datetime.now()
        );
        insert job;
        
        // 2. EncryptionJobItemレコードを一括作成
        List<fem__EncryptionJobItem__c> jobItems = new List<fem__EncryptionJobItem__c>();
        for (EncryptionJobItemRequest item : jobRequest.items) {
            jobItems.add(new fem__EncryptionJobItem__c(
                fem__ParentJob__c = job.Id,
                fem__ObjectApiName__c = item.objectApiName,
                fem__FieldApiName__c = item.fieldApiName,
                fem__Action__c = item.action,
                fem__Scheme__c = item.scheme,
                fem__Status__c = 'Queued'
            ));
        }
        insert jobItems;
        
        // 3. Queueable非同期処理を開始
        System.enqueueJob(new EncryptionQueueableJob(job.Id));
        
        return job.Id;
    }
    
    /**
     * @description 単一フィールドの暗号化/解除を実行
     * @param jobItemId 処理対象のジョブアイテムID
     */
    public static void processFieldEncryption(Id jobItemId) {
        fem__EncryptionJobItem__c jobItem = [
            SELECT Id, fem__ObjectApiName__c, fem__FieldApiName__c, 
                   fem__Action__c, fem__Scheme__c, fem__ParentJob__c
            FROM fem__EncryptionJobItem__c 
            WHERE Id = :jobItemId
        ];
        
        try {
            // ジョブアイテムのステータスを実行中に更新
            jobItem.fem__Status__c = 'InProgress';
            update jobItem;
            
            // 実際の暗号化処理
            if (jobItem.fem__Action__c == 'Encrypt') {
                encryptSingleField(jobItem.fem__ObjectApiName__c, jobItem.fem__FieldApiName__c, jobItem.fem__Scheme__c);
            } else if (jobItem.fem__Action__c == 'Decrypt') {
                decryptSingleField(jobItem.fem__ObjectApiName__c, jobItem.fem__FieldApiName__c);
            }
            
            // 成功時のステータス更新
            jobItem.fem__Status__c = 'Succeeded';
            jobItem.fem__ErrorMessage__c = null;
            update jobItem;
            
            // 親ジョブの成功カウントを更新
            updateJobProgress(jobItem.fem__ParentJob__c, true);
            
        } catch (Exception e) {
            // エラー時のステータス更新
            jobItem.fem__Status__c = 'Failed';
            jobItem.fem__ErrorMessage__c = e.getMessage();
            update jobItem;
            
            // 親ジョブの失敗カウントを更新
            updateJobProgress(jobItem.fem__ParentJob__c, false);
            
            System.debug('Field encryption failed: ' + e.getMessage());
        }
    }
    
    /**
     * @description 単一フィールドを暗号化
     * @param objectApiName オブジェクトAPI名
     * @param fieldApiName フィールドAPI名
     * @param scheme 暗号化スキーム
     */
    private static void encryptSingleField(String objectApiName, String fieldApiName, String scheme) {
        try {
            // MetadataServiceクライアントの初期化
            MetadataService.MetadataPort service = createMetadataService();
            
            // 既存のフィールド定義を取得
            String fullFieldName = objectApiName + '.' + fieldApiName;
            MetadataService.IReadResult readResult = service.readMetadata('CustomField', new String[] { fullFieldName });
            
            if (readResult == null || readResult.getRecords() == null || readResult.getRecords().isEmpty()) {
                throw new EncryptionException('フィールドが見つかりません: ' + fullFieldName);
            }
            
            MetadataService.CustomField field = (MetadataService.CustomField) readResult.getRecords()[0];
            
            // 暗号化設定の適用
            field.encrypted = true;
            
            // 暗号化マスクタイプの設定
            if (scheme == 'Deterministic') {
                field.maskType = 'creditCard'; // Deterministicの場合のマスクタイプ
            } else {
                field.maskType = 'all'; // Probabilisticの場合のマスクタイプ
            }
            
            // フィールドの更新
            MetadataService.SaveResult[] results = service.updateMetadata(new MetadataService.Metadata[] { field });
            
            // 結果の検証
            if (results == null || results.isEmpty() || !results[0].success) {
                String errorMessage = 'フィールド暗号化に失敗しました';
                if (results != null && !results.isEmpty() && results[0].errors != null && !results[0].errors.isEmpty()) {
                    errorMessage += ': ' + results[0].errors[0].message;
                }
                throw new EncryptionException(errorMessage);
            }
            
            System.debug('Field encrypted successfully: ' + fullFieldName + ' with scheme: ' + scheme);
            
        } catch (Exception e) {
            System.debug('Field encryption failed: ' + e.getMessage());
            throw new EncryptionException('フィールド暗号化処理でエラーが発生しました: ' + e.getMessage());
        }
    }
    
    /**
     * @description 単一フィールドの暗号化を解除
     * @param objectApiName オブジェクトAPI名
     * @param fieldApiName フィールドAPI名
     */
    private static void decryptSingleField(String objectApiName, String fieldApiName) {
        try {
            // MetadataServiceクライアントの初期化
            MetadataService.MetadataPort service = createMetadataService();
            
            // 既存のフィールド定義を取得
            String fullFieldName = objectApiName + '.' + fieldApiName;
            MetadataService.IReadResult readResult = service.readMetadata('CustomField', new String[] { fullFieldName });
            
            if (readResult == null || readResult.getRecords() == null || readResult.getRecords().isEmpty()) {
                throw new EncryptionException('フィールドが見つかりません: ' + fullFieldName);
            }
            
            MetadataService.CustomField field = (MetadataService.CustomField) readResult.getRecords()[0];
            
            // 暗号化設定の解除
            field.encrypted = false;
            field.maskType = null; // マスクタイプをクリア
            
            // フィールドの更新
            MetadataService.SaveResult[] results = service.updateMetadata(new MetadataService.Metadata[] { field });
            
            // 結果の検証
            if (results == null || results.isEmpty() || !results[0].success) {
                String errorMessage = 'フィールド暗号化解除に失敗しました';
                if (results != null && !results.isEmpty() && results[0].errors != null && !results[0].errors.isEmpty()) {
                    errorMessage += ': ' + results[0].errors[0].message;
                }
                throw new EncryptionException(errorMessage);
            }
            
            System.debug('Field decrypted successfully: ' + fullFieldName);
            
        } catch (Exception e) {
            System.debug('Field decryption failed: ' + e.getMessage());
            throw new EncryptionException('フィールド暗号化解除処理でエラーが発生しました: ' + e.getMessage());
        }
    }
    
    /**
     * @description MetadataServiceクライアントを作成
     * @return 設定済みのMetadataServiceクライアント
     */
    private static MetadataService.MetadataPort createMetadataService() {
        MetadataService.MetadataPort service = new MetadataService.MetadataPort();
        service.SessionHeader = new MetadataService.SessionHeader_element();
        service.SessionHeader.sessionId = UserInfo.getSessionId();
        return service;
    }
    
    /**
     * @description 暗号化処理のシミュレーション（仮実装）
     */
    private static void simulateEncryptionProcess() {
        // 処理時間をシミュレート（1-2秒）
        Long startTime = System.currentTimeMillis();
        Integer delay = Math.mod(Math.abs(Crypto.getRandomInteger()), 1000) + 1000; // 1-2秒
        while (System.currentTimeMillis() - startTime < delay) {
            // 待機
        }
        
        // ランダムにエラーを発生させる（テスト用）
        Integer randomNum = Math.mod(Math.abs(Crypto.getRandomInteger()), 10);
        if (randomNum == 0) { // 10%の確率でエラー
            throw new EncryptionException('シミュレーションエラー: 暗号化処理に失敗しました');
        }
        
        System.debug('Field encryption simulation completed successfully');
    }
    
    /**
     * @description 親ジョブの進捗を更新
     * @param jobId ジョブID
     * @param isSuccess 成功フラグ
     */
    private static void updateJobProgress(Id jobId, Boolean isSuccess) {
        fem__EncryptionJob__c job = [
            SELECT Id, fem__Succeeded__c, fem__Failed__c, fem__TotalItems__c
            FROM fem__EncryptionJob__c 
            WHERE Id = :jobId
        ];
        
        if (isSuccess) {
            job.fem__Succeeded__c = (job.fem__Succeeded__c != null ? job.fem__Succeeded__c : 0) + 1;
        } else {
            job.fem__Failed__c = (job.fem__Failed__c != null ? job.fem__Failed__c : 0) + 1;
        }
        
        // ジョブ完了チェック
        Decimal totalProcessed = (job.fem__Succeeded__c != null ? job.fem__Succeeded__c : 0) + 
                                (job.fem__Failed__c != null ? job.fem__Failed__c : 0);
        
        if (totalProcessed >= job.fem__TotalItems__c) {
            job.fem__Status__c = 'Completed';
            job.fem__EndedAt__c = Datetime.now();
        }
        
        update job;
    }
    
    /**
     * @description ジョブ進捗情報のラッパークラス
     */
    public class JobProgressInfo {
        @AuraEnabled public Id jobId { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Integer totalItems { get; set; }
        @AuraEnabled public Integer succeededItems { get; set; }
        @AuraEnabled public Integer failedItems { get; set; }
        @AuraEnabled public Datetime startedAt { get; set; }
        @AuraEnabled public Datetime endedAt { get; set; }
        
        @AuraEnabled
        public Integer getProcessedItems() {
            return succeededItems + failedItems;
        }
        
        @AuraEnabled
        public Decimal getProgressPercentage() {
            if (totalItems == 0) return 0;
            return (Decimal.valueOf(getProcessedItems()) / Decimal.valueOf(totalItems) * 100).setScale(1);
        }
    }
    
    /**
     * @description 暗号化ジョブリクエストのラッパークラス
     */
    public class EncryptionJobRequest {
        public List<EncryptionJobItemRequest> items { get; set; }
        
        public EncryptionJobRequest() {
            this.items = new List<EncryptionJobItemRequest>();
        }
    }
    
    /**
     * @description 暗号化ジョブアイテムリクエストのラッパークラス
     */
    public class EncryptionJobItemRequest {
        public String objectApiName { get; set; }
        public String fieldApiName { get; set; }
        public String action { get; set; } // 'Encrypt' or 'Decrypt'
        public String scheme { get; set; } // 'Probabilistic' or 'Deterministic'
    }
    
    /**
     * @description 暗号化処理用カスタム例外
     */
    public class EncryptionException extends Exception {}
}
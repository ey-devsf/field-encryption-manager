/**
 * @description 暗号化処理の非同期実行用Queueableクラス
 * ジョブアイテムを順次処理し、必要に応じて次のQueueableを連鎖
 */
public class EncryptionQueueableJob implements Queueable {
    
    private Id jobId;
    private Integer batchSize;
    private static final Integer DEFAULT_BATCH_SIZE = 1; // フィールド暗号化は1件ずつ処理
    
    /**
     * @description コンストラクタ
     * @param jobId 処理対象のジョブID
     */
    public EncryptionQueueableJob(Id jobId) {
        this(jobId, DEFAULT_BATCH_SIZE);
    }
    
    /**
     * @description コンストラクタ（バッチサイズ指定）
     * @param jobId 処理対象のジョブID
     * @param batchSize バッチサイズ
     */
    public EncryptionQueueableJob(Id jobId, Integer batchSize) {
        this.jobId = jobId;
        this.batchSize = batchSize;
    }
    
    /**
     * @description Queueableの実行メソッド
     * @param context 実行コンテキスト
     */
    public void execute(QueueableContext context) {
        try {
            // ジョブの状態をチェック
            fem__EncryptionJob__c job = getJob();
            if (job == null || job.fem__Status__c != 'Running') {
                System.debug('Job is not in running state: ' + (job != null ? job.fem__Status__c : 'null'));
                return;
            }
            
            // 待機中のジョブアイテムを取得
            List<fem__EncryptionJobItem__c> pendingItems = getPendingJobItems();
            
            if (pendingItems.isEmpty()) {
                System.debug('No pending items found for job: ' + jobId);
                checkAndCompleteJob();
                return;
            }
            
            // バッチサイズ分のアイテムを処理
            Integer processCount = Math.min(batchSize, pendingItems.size());
            List<fem__EncryptionJobItem__c> itemsToProcess = new List<fem__EncryptionJobItem__c>();
            
            for (Integer i = 0; i < processCount; i++) {
                itemsToProcess.add(pendingItems[i]);
            }
            
            // 各アイテムを処理
            for (fem__EncryptionJobItem__c item : itemsToProcess) {
                processJobItem(item);
            }
            
            // 残りのアイテムがある場合は次のQueueableを実行
            if (pendingItems.size() > processCount) {
                if (!hasReachedQueueableLimit()) {
                    System.enqueueJob(new EncryptionQueueableJob(jobId, batchSize));
                } else {
                    // Queueable制限に達した場合はバッチジョブにフォールバック
                    System.debug('Queueable limit reached, falling back to batch job');
                    Database.executeBatch(new EncryptionBatchJob(jobId), 1);
                }
            } else {
                // すべてのアイテムが処理済みの場合、ジョブ完了をチェック
                checkAndCompleteJob();
            }
            
        } catch (Exception e) {
            System.debug('Error in EncryptionQueueableJob: ' + e.getMessage());
            handleJobError(e.getMessage());
        }
    }
    
    /**
     * @description ジョブアイテムを処理
     * @param item 処理対象のジョブアイテム
     */
    private void processJobItem(fem__EncryptionJobItem__c item) {
        try {
            FemEncryptionService.processFieldEncryption(item.Id);
        } catch (Exception e) {
            System.debug('Error processing job item ' + item.Id + ': ' + e.getMessage());
            // 個別のエラーはFemEncryptionService内で処理済み
        }
    }
    
    /**
     * @description ジョブ情報を取得
     * @return ジョブレコード
     */
    private fem__EncryptionJob__c getJob() {
        try {
            return [
                SELECT Id, fem__Status__c, fem__TotalItems__c, fem__Succeeded__c, fem__Failed__c
                FROM fem__EncryptionJob__c 
                WHERE Id = :jobId
                LIMIT 1
            ];
        } catch (QueryException e) {
            System.debug('Job not found: ' + jobId);
            return null;
        }
    }
    
    /**
     * @description 待機中のジョブアイテムを取得
     * @return 待機中のジョブアイテムリスト
     */
    private List<fem__EncryptionJobItem__c> getPendingJobItems() {
        return [
            SELECT Id, fem__ObjectApiName__c, fem__FieldApiName__c, fem__Action__c, fem__Scheme__c
            FROM fem__EncryptionJobItem__c 
            WHERE fem__ParentJob__c = :jobId 
            AND fem__Status__c = 'Queued'
            ORDER BY CreatedDate
            LIMIT :batchSize
        ];
    }
    
    /**
     * @description Queueableの制限チェック（簡易実装）
     * @return 制限に達している場合true
     */
    private Boolean hasReachedQueueableLimit() {
        // 実際の実装では、組織のQueueable制限を考慮
        // 現在は簡易的にfalseを返す（工程5で詳細実装予定）
        return false;
    }
    
    /**
     * @description ジョブ完了をチェックし、必要に応じて完了処理を実行
     */
    private void checkAndCompleteJob() {
        fem__EncryptionJob__c job = getJob();
        if (job == null) return;
        
        // 残りの待機中アイテムがあるかチェック
        Integer pendingCount = [
            SELECT COUNT() 
            FROM fem__EncryptionJobItem__c 
            WHERE fem__ParentJob__c = :jobId 
            AND fem__Status__c IN ('Queued', 'InProgress')
        ];
        
        if (pendingCount == 0) {
            // すべてのアイテムが処理完了
            job.fem__Status__c = 'Completed';
            job.fem__EndedAt__c = Datetime.now();
            update job;
            
            System.debug('Job completed: ' + jobId);
        }
    }
    
    /**
     * @description ジョブエラー処理
     * @param errorMessage エラーメッセージ
     */
    private void handleJobError(String errorMessage) {
        try {
            fem__EncryptionJob__c job = getJob();
            if (job != null) {
                job.fem__Status__c = 'Failed';
                job.fem__EndedAt__c = Datetime.now();
                update job;
            }
        } catch (Exception e) {
            System.debug('Error updating job status: ' + e.getMessage());
        }
    }
}

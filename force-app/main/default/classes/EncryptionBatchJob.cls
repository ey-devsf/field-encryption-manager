/**
 * @description 暗号化処理のバッチジョブクラス
 * Queueable制限に達した場合のフォールバック処理
 */
public class EncryptionBatchJob implements Database.Batchable<fem__EncryptionJobItem__c>, Database.Stateful {
    
    private Id jobId;
    private Integer processedCount = 0;
    private Integer errorCount = 0;
    
    /**
     * @description コンストラクタ
     * @param jobId 処理対象のジョブID
     */
    public EncryptionBatchJob(Id jobId) {
        this.jobId = jobId;
    }
    
    /**
     * @description バッチ開始時の処理
     * @param context バッチコンテキスト
     * @return 処理対象のジョブアイテムクエリ
     */
    public Iterable<fem__EncryptionJobItem__c> start(Database.BatchableContext context) {
        System.debug('Starting EncryptionBatchJob for job: ' + jobId);
        
        return [
            SELECT Id, fem__ObjectApiName__c, fem__FieldApiName__c, 
                   fem__Action__c, fem__Scheme__c, fem__ParentJob__c
            FROM fem__EncryptionJobItem__c 
            WHERE fem__ParentJob__c = :jobId 
            AND fem__Status__c = 'Queued'
            ORDER BY CreatedDate
        ];
    }
    
    /**
     * @description バッチ実行時の処理
     * @param context バッチコンテキスト
     * @param jobItems 処理対象のジョブアイテムリスト
     */
    public void execute(Database.BatchableContext context, List<fem__EncryptionJobItem__c> jobItems) {
        System.debug('Executing batch for ' + jobItems.size() + ' items');
        
        for (fem__EncryptionJobItem__c item : jobItems) {
            try {
                FemEncryptionService.processFieldEncryption(item.Id);
                processedCount++;
            } catch (Exception e) {
                errorCount++;
                System.debug('Error processing item ' + item.Id + ': ' + e.getMessage());
            }
        }
    }
    
    /**
     * @description バッチ完了時の処理
     * @param context バッチコンテキスト
     */
    public void finish(Database.BatchableContext context) {
        System.debug('EncryptionBatchJob finished. Processed: ' + processedCount + ', Errors: ' + errorCount);
        
        try {
            // ジョブの最終状態を確認・更新
            checkAndCompleteJob();
            
        } catch (Exception e) {
            System.debug('Error in batch finish: ' + e.getMessage());
        }
    }
    
    /**
     * @description ジョブ完了チェックと状態更新
     */
    private void checkAndCompleteJob() {
        fem__EncryptionJob__c job = [
            SELECT Id, fem__Status__c, fem__TotalItems__c, fem__Succeeded__c, fem__Failed__c
            FROM fem__EncryptionJob__c 
            WHERE Id = :jobId
            LIMIT 1
        ];
        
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
            
            System.debug('Job completed via batch: ' + jobId);
        }
    }
}

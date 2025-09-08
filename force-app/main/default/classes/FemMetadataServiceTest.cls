/**
 * @description FemMetadataServiceのテストクラス
 */
@isTest
public class FemMetadataServiceTest {
    
    @isTest
    static void testGetAccessibleObjects() {
        // テスト実行
        Test.startTest();
        List<FemMetadataService.ObjectInfo> objects = FemMetadataService.getAccessibleObjects();
        Test.stopTest();
        
        // 検証
        System.assertNotEquals(null, objects, 'オブジェクト一覧がnullであってはならない');
        System.assert(objects.size() > 0, '少なくとも1つのオブジェクトが返されるべき');
        
        // 標準的なオブジェクトが含まれているかチェック
        Boolean hasAccount = false;
        Boolean hasSystemObject = false;
        
        for (FemMetadataService.ObjectInfo obj : objects) {
            // Accountオブジェクトのチェック
            if (obj.apiName == 'Account') {
                hasAccount = true;
                System.assertEquals('取引先', obj.label, 'Accountのラベルが正しくない');
                System.assertEquals('standard:account', obj.iconName, 'Accountのアイコンが正しくない');
                System.assertEquals('standard', obj.type, 'Accountのタイプが正しくない');
            }
            
            // システムオブジェクトが除外されているかチェック
            String apiName = obj.apiName.toLowerCase();
            if (apiName.contains('history') || apiName.contains('share') || 
                apiName.contains('feed') || apiName.startsWith('apex') ||
                apiName.startsWith('setup') || apiName.startsWith('user')) {
                hasSystemObject = true;
            }
        }
        
        System.assert(hasAccount, 'Accountオブジェクトが含まれていない');
        System.assert(!hasSystemObject, 'システムオブジェクトが除外されていない');
        
        // 全てのオブジェクトがビジネス関連であることを確認
        for (FemMetadataService.ObjectInfo obj : objects) {
            System.assertNotEquals(null, obj.label, 'ラベルがnullであってはならない');
            System.assertNotEquals('', obj.label, 'ラベルが空であってはならない');
            System.assert(obj.type == 'standard' || obj.type == 'custom' || obj.type == 'managed', 
                         '適切なタイプが設定されていない: ' + obj.type);
        }
    }
    
    @isTest
    static void testGetObjectFields() {
        // テスト実行
        Test.startTest();
        List<FemMetadataService.FieldInfo> fields = FemMetadataService.getObjectFields('Account');
        Test.stopTest();
        
        // 検証
        System.assertNotEquals(null, fields, 'フィールド一覧がnullであってはならない');
        System.assert(fields.size() > 0, '少なくとも1つのフィールドが返されるべき');
        
        // Nameフィールドが含まれているかチェック
        Boolean hasName = false;
        for (FemMetadataService.FieldInfo field : fields) {
            if (field.apiName == 'Name') {
                hasName = true;
                System.assertEquals('取引先名', field.label, 'Nameフィールドのラベルが正しくない');
                System.assertEquals('STRING', field.type, 'Nameフィールドのタイプが正しくない');
                System.assertEquals(true, field.canEncrypt, 'Nameフィールドは暗号化可能であるべき');
                break;
            }
        }
        System.assert(hasName, 'Nameフィールドが含まれていない');
    }
    
    @isTest
    static void testGetObjectFieldsWithInvalidObject() {
        // 無効なオブジェクト名でテスト
        try {
            Test.startTest();
            FemMetadataService.getObjectFields('InvalidObject__c');
            Test.stopTest();
            System.assert(false, '例外が発生するべき');
        } catch (AuraHandledException e) {
            System.assert(e.getMessage().contains('指定されたオブジェクトが見つかりません'), 
                         '適切なエラーメッセージが返されるべき');
        }
    }
    
    @isTest
    static void testObjectInfoWrapper() {
        // ObjectInfoのテスト
        FemMetadataService.ObjectInfo objInfo = new FemMetadataService.ObjectInfo(
            'TestObject__c', 'テストオブジェクト', 'standard:custom', 'custom', true, 'test'
        );
        
        System.assertEquals('TestObject__c', objInfo.apiName);
        System.assertEquals('テストオブジェクト', objInfo.label);
        System.assertEquals('standard:custom', objInfo.iconName);
        System.assertEquals('custom', objInfo.type);
        System.assertEquals(true, objInfo.isCustom);
        System.assertEquals('test', objInfo.namespacePrefix);
    }
    
    @isTest
    static void testFieldInfoWrapper() {
        // FieldInfoのテスト
        FemMetadataService.FieldInfo fieldInfo = new FemMetadataService.FieldInfo();
        
        // デフォルト値の確認
        System.assertEquals(false, fieldInfo.isEncrypted);
        System.assertEquals(false, fieldInfo.canEncrypt);
        System.assertEquals('Ready', fieldInfo.status);
        System.assertEquals(false, fieldInfo.isUnique);
        System.assertEquals(false, fieldInfo.isExternalId);
        System.assertEquals(false, fieldInfo.isCustom);
    }
    
    @isTest
    static void testComparators() {
        // ObjectInfoComparatorのテスト
        FemMetadataService.ObjectInfo obj1 = new FemMetadataService.ObjectInfo(
            'Account', 'A取引先', 'standard:account', 'standard', false, null
        );
        FemMetadataService.ObjectInfo obj2 = new FemMetadataService.ObjectInfo(
            'Contact', 'B連絡先', 'standard:contact', 'standard', false, null
        );
        
        FemMetadataService.ObjectInfoComparator objComparator = new FemMetadataService.ObjectInfoComparator();
        System.assert(objComparator.compare(obj1, obj2) < 0, 'オブジェクトのソートが正しくない');
        
        // FieldInfoComparatorのテスト
        FemMetadataService.FieldInfo field1 = new FemMetadataService.FieldInfo();
        field1.label = 'Aフィールド';
        FemMetadataService.FieldInfo field2 = new FemMetadataService.FieldInfo();
        field2.label = 'Bフィールド';
        
        FemMetadataService.FieldInfoComparator fieldComparator = new FemMetadataService.FieldInfoComparator();
        System.assert(fieldComparator.compare(field1, field2) < 0, 'フィールドのソートが正しくない');
    }
}

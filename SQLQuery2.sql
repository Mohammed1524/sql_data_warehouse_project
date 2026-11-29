USE dm_course;
GO

-- عرض كل الجداول الموجودة في الـ bronze schema
SELECT 
    TABLE_SCHEMA AS [Layer],
    TABLE_NAME AS [Table_Name]
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'bronze'
ORDER BY TABLE_NAME;
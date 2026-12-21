USE stride_store;
SET @upgrade_sql=IF(
    EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE()
    AND table_name='products' AND column_name='archived_at'),
    'DO 0', 'ALTER TABLE products ADD COLUMN archived_at DATETIME NULL');
PREPARE inventory_change FROM @upgrade_sql;
EXECUTE inventory_change;
DEALLOCATE PREPARE inventory_change;
START TRANSACTION;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'Nike Air Max 270',1,989900,'Shoes','#1f2937'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='AH8050-037')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='Nike Air Max 270');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'AH8050-037','AH8050-037.png' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'adidas Adilette Shower',2,189900,'Slides','#397398'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='JP5782')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='adidas Adilette Shower');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'JP5782','JP5782.jpg' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'adidas Handball Spezial',1,849900,'Shoes','#346549'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='KI8685')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='adidas Handball Spezial');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'KI8685','KI8685.jpg' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'Nike Offcourt Adjust',2,289900,'Slides','#222222'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='DQ9624-001')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='Nike Offcourt Adjust');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'DQ9624-001','DQ9624-001.png' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'Nike Cortez Leather',1,649900,'Shoes','#171717'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='DM4044-001')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='Nike Cortez Leather');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'DM4044-001','DM4044-001.png' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'adidas Adilette Lite',2,239900,'Slides','#e6d9c7'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='IE2988')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='adidas Adilette Lite');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'IE2988','IE2988.jpg' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'adidas Superstar II',1,799900,'Shoes','#f8f8f8'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='KI0979')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='adidas Superstar II');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'KI0979','KI0979.jpg' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'Nike Victori One Shower',2,199900,'Slides','#25437a'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='CZ5478-400')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='Nike Victori One Shower');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'CZ5478-400','CZ5478-400.png' WHERE ROW_COUNT()=1;

INSERT INTO variants(product,size,stock,minimum)
SELECT ph.product, sizes.eu, 3+MOD(ph.product+sizes.eu,6),2
FROM product_photos ph
CROSS JOIN (SELECT 39 AS eu UNION ALL SELECT 40 UNION ALL SELECT 41
            UNION ALL SELECT 42 UNION ALL SELECT 43 UNION ALL SELECT 44) sizes
WHERE ph.style_code IS NOT NULL
AND NOT EXISTS (SELECT 1 FROM variants v WHERE v.product=ph.product)
ORDER BY ph.product,sizes.eu;
COMMIT;
SELECT COUNT(DISTINCT ph.product) AS models,COUNT(DISTINCT v.id) AS sizes FROM product_photos ph
 JOIN variants v ON v.product=ph.product WHERE ph.style_code IS NOT NULL;
SELECT p.title, p.piastres/100 AS price_egp FROM products p
 JOIN product_photos ph ON ph.product=p.id WHERE ph.style_code IN ('AH8050-037','JP5782','KI8685','DQ9624-001','DM4044-001','IE2988','KI0979','CZ5478-400') ORDER BY p.id;

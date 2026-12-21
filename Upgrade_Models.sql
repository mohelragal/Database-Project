USE stride_store;
CREATE TABLE IF NOT EXISTS product_photos (
  product INT PRIMARY KEY,
  style_code VARCHAR(32) UNIQUE,
  filename VARCHAR(128) NOT NULL,
  FOREIGN KEY (product) REFERENCES products(id)
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS receipt_names (
  sale INT NOT NULL,
  variant INT NOT NULL,
  title VARCHAR(140) NOT NULL,
  PRIMARY KEY(sale,variant),
  FOREIGN KEY(sale,variant) REFERENCES sale_items(sale,variant)
) ENGINE=InnoDB;
START TRANSACTION;
INSERT INTO receipt_names(sale,variant,title)
SELECT i.sale,i.variant,p.title
FROM sale_items i JOIN variants v ON v.id=i.variant JOIN products p ON p.id=v.product
LEFT JOIN receipt_names n ON n.sale=i.sale AND n.variant=i.variant
WHERE n.sale IS NULL AND p.id BETWEEN 1 AND 8;

UPDATE products SET title='PUMA Speedcat OG',color='#bc2033' WHERE id=1 AND title='Cairo Runner';
INSERT INTO product_photos(product,style_code,filename)
SELECT 1,'398846_02','398846_02.jpg' WHERE ROW_COUNT()=1
ON DUPLICATE KEY UPDATE style_code='398846_02', filename='398846_02.jpg';

UPDATE products SET title='adidas Adilette 22',color='#ded6c8' WHERE id=2 AND title='Lagoon Slide';
INSERT INTO product_photos(product,style_code,filename)
SELECT 2,'IF3673','IF3673.jpg' WHERE ROW_COUNT()=1
ON DUPLICATE KEY UPDATE style_code='IF3673', filename='IF3673.jpg';

UPDATE products SET title='adidas Campus 00s',color='#adadad' WHERE id=3 AND title='Dune Low';
INSERT INTO product_photos(product,style_code,filename)
SELECT 3,'IH6738','IH6738.jpg' WHERE ROW_COUNT()=1
ON DUPLICATE KEY UPDATE style_code='IH6738', filename='IH6738.jpg';

UPDATE products SET title='PUMA Leadcat 2.0',color='#192139' WHERE id=4 AND title='Midnight Slide';
INSERT INTO product_photos(product,style_code,filename)
SELECT 4,'384139_04','384139_04.jpg' WHERE ROW_COUNT()=1
ON DUPLICATE KEY UPDATE style_code='384139_04', filename='384139_04.jpg';

UPDATE products SET title='Nike Air Max 90',color='#eeeeee' WHERE id=5 AND title='Delta Court';
INSERT INTO product_photos(product,style_code,filename)
SELECT 5,'JF2382-100','JF2382-100.png' WHERE ROW_COUNT()=1
ON DUPLICATE KEY UPDATE style_code='JF2382-100', filename='JF2382-100.png';

UPDATE products SET title='Nike Offcourt',color='#131313' WHERE id=6 AND title='Coral Slide';
INSERT INTO product_photos(product,style_code,filename)
SELECT 6,'BQ4639-001','BQ4639-001.png' WHERE ROW_COUNT()=1
ON DUPLICATE KEY UPDATE style_code='BQ4639-001', filename='BQ4639-001.png';

UPDATE products SET title='PUMA Suede Classic XXI',color='#171717' WHERE id=7 AND title='Olive Trail';
INSERT INTO product_photos(product,style_code,filename)
SELECT 7,'374915_12','374915_12.jpg' WHERE ROW_COUNT()=1
ON DUPLICATE KEY UPDATE style_code='374915_12', filename='374915_12.jpg';

UPDATE products SET title='PUMA Shibui Cat',color='#e1dbca' WHERE id=8 AND title='Sand Slide';
INSERT INTO product_photos(product,style_code,filename)
SELECT 8,'385296_03','385296_03.jpg' WHERE ROW_COUNT()=1
ON DUPLICATE KEY UPDATE style_code='385296_03', filename='385296_03.jpg';

COMMIT;
SELECT p.id,p.title,ph.filename FROM products p
JOIN product_photos ph ON ph.product=p.id WHERE p.id BETWEEN 1 AND 8 ORDER BY p.id;
SELECT COUNT(*) AS total_products, COUNT(ph.filename) AS with_photos
FROM products p LEFT JOIN product_photos ph ON ph.product=p.id;

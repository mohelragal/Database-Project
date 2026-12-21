-- STRIDE | MySQL 8.0.29+ | Run the entire file in MySQL Workbench.
-- This script does not delete or replace any existing store records.
CREATE DATABASE IF NOT EXISTS stride_store CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE stride_store;
SET time_zone = '+00:00';

CREATE TABLE IF NOT EXISTS users (
  id INT AUTO_INCREMENT PRIMARY KEY, name VARCHAR(100) NOT NULL CHECK(trim(name)<>''),
 email VARCHAR(254) NOT NULL UNIQUE CHECK(email LIKE '_%@_%._%'),
 password_hash VARCHAR(255) NOT NULL, role VARCHAR(12) NOT NULL CHECK(role IN ('admin','customer'))
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS suppliers (
  id INT AUTO_INCREMENT PRIMARY KEY,name VARCHAR(100) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS products (
  id INT AUTO_INCREMENT PRIMARY KEY,title VARCHAR(140) NOT NULL UNIQUE CHECK(trim(title)<>''),
 supplier INT NOT NULL,
 piastres INT NOT NULL CHECK(piastres BETWEEN 1 AND 10000000),
 archived_at DATETIME NULL,
 category VARCHAR(10) NOT NULL CHECK(category IN ('Shoes','Slides')),
 color VARCHAR(7) NOT NULL CHECK(color REGEXP '^#[0-9a-fA-F]{6}$'),
  FOREIGN KEY (supplier) REFERENCES suppliers(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS variants (
  id INT AUTO_INCREMENT PRIMARY KEY, product INT NOT NULL,
 size INT NOT NULL CHECK(size BETWEEN 30 AND 50),
 stock INT NOT NULL CHECK(stock BETWEEN 0 AND 1000000),
 minimum INT NOT NULL CHECK(minimum BETWEEN 0 AND 999999), UNIQUE(product,size),
  FOREIGN KEY (product) REFERENCES products(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS purchases (
  id INT AUTO_INCREMENT PRIMARY KEY,variant INT NOT NULL,
 qty INT NOT NULL CHECK(qty BETWEEN 1 AND 10000),
 placed DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,received DATETIME, CHECK(received>=placed),
  FOREIGN KEY (variant) REFERENCES variants(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS promos (
  code VARCHAR(20) PRIMARY KEY CHECK(char_length(trim(code)) BETWEEN 1 AND 20),
 percent INT NOT NULL CHECK(percent BETWEEN 1 AND 90),
 active INT NOT NULL CHECK(active IN(0,1))
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS cart (
  buyer INT NOT NULL, variant INT NOT NULL,
 qty INT NOT NULL CHECK(qty BETWEEN 1 AND 999), PRIMARY KEY(buyer,variant),
  FOREIGN KEY (buyer) REFERENCES users(id),
  FOREIGN KEY (variant) REFERENCES variants(id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS sales (
  id INT AUTO_INCREMENT PRIMARY KEY,buyer INT NOT NULL,
 paid DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,code VARCHAR(20),
 rate INT NOT NULL, CHECK((code IS NULL AND rate=0) OR (code IS NOT NULL AND rate BETWEEN 1 AND 90)),
  FOREIGN KEY (buyer) REFERENCES users(id),
  FOREIGN KEY (code) REFERENCES promos(code)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS sale_items (
  sale INT NOT NULL,variant INT NOT NULL,
 qty INT NOT NULL CHECK(qty BETWEEN 1 AND 999),
 price INT NOT NULL CHECK(price BETWEEN 1 AND 10000000),PRIMARY KEY(sale,variant),
  FOREIGN KEY (sale) REFERENCES sales(id),
  FOREIGN KEY (variant) REFERENCES variants(id)
) ENGINE=InnoDB;


DELIMITER $$
CREATE TRIGGER IF NOT EXISTS pending_only BEFORE INSERT ON purchases FOR EACH ROW
BEGIN
  IF NEW.received IS NOT NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Start with a pending order';
  END IF;
END$$

CREATE TRIGGER IF NOT EXISTS receive_once BEFORE UPDATE ON purchases FOR EACH ROW
BEGIN
  IF OLD.received IS NOT NULL OR NEW.received IS NULL OR OLD.variant <> NEW.variant
     OR OLD.qty <> NEW.qty OR OLD.placed <> NEW.placed OR OLD.id <> NEW.id THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Only pending deliveries can be confirmed';
  END IF;
END$$

CREATE TRIGGER IF NOT EXISTS restock AFTER UPDATE ON purchases FOR EACH ROW
BEGIN
  UPDATE variants SET stock = stock + NEW.qty WHERE id = NEW.variant;
END$$

CREATE TRIGGER IF NOT EXISTS valid_sale BEFORE INSERT ON sales FOR EACH ROW
BEGIN
  IF NOT EXISTS (SELECT 1 FROM users WHERE id=NEW.buyer AND role='customer')
     OR (NEW.code IS NOT NULL AND NOT EXISTS
         (SELECT 1 FROM promos WHERE code=NEW.code AND active=1 AND percent=NEW.rate)) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Invalid customer or discount';
  END IF;
END$$

CREATE TRIGGER IF NOT EXISTS sell AFTER INSERT ON sale_items FOR EACH ROW
BEGIN
  UPDATE variants SET stock=stock-NEW.qty WHERE id=NEW.variant;
END$$

CREATE TRIGGER IF NOT EXISTS keep_supplier BEFORE UPDATE ON products FOR EACH ROW
BEGIN
  IF OLD.supplier <> NEW.supplier AND EXISTS (
    SELECT 1 FROM purchases p JOIN variants v ON v.id=p.variant
    WHERE v.product=OLD.id AND p.received IS NULL
  ) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Receive pending orders before changing supplier';
  END IF;
END$$
DELIMITER ;

CREATE OR REPLACE VIEW totals AS
 SELECT s.id,s.buyer,s.paid,s.code,s.rate,
        ROUND(SUM(l.qty*l.price)*(100-s.rate)/100,0) AS net
 FROM sales s JOIN sale_items l ON s.id=l.sale
 GROUP BY s.id,s.buyer,s.paid,s.code,s.rate;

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

SET @upgrade_sql=IF(
    EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema=DATABASE()
    AND table_name='products' AND column_name='archived_at'),
    'DO 0', 'ALTER TABLE products ADD COLUMN archived_at DATETIME NULL');
PREPARE inventory_change FROM @upgrade_sql;
EXECUTE inventory_change;
DEALLOCATE PREPARE inventory_change;

USE stride_store;
SET time_zone = '+00:00';
-- Only seed a completely empty store. Roll back every insert if one fails.
DELIMITER $$
CREATE PROCEDURE IF NOT EXISTS stride_seed_v1()
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;
  START TRANSACTION;
  IF NOT EXISTS (SELECT 1 FROM users)
     AND NOT EXISTS (SELECT 1 FROM suppliers)
     AND NOT EXISTS (SELECT 1 FROM promos) THEN
    INSERT INTO users VALUES
    (1,'Nora','admin@stride.test','sample1:6d8304d97e108db8a4bef82b15a23e449cfb3f96f5726fca65414b3c82880981','admin'),
    (2,'Omar','omar@stride.test','sample2:8861b3a38cda5a8856571e0a86a92fa8d9f955ccfcd21aa5994efbf173be7a5d','customer'),
    (3,'Mona','mona@stride.test','sample3:9224c0c415f755378f9b616d2f476d2bacea68923c9d79de973894a7c988d348','customer');
    INSERT INTO suppliers VALUES(1,'Delta Footwear'),(2,'Coast Supply');
    -- Prices are integer piastres. 145000 piastres = EGP 1450.
    INSERT INTO products(id,title,supplier,piastres,category,color) VALUES
    (1,'PUMA Speedcat OG',1,145000,'Shoes','#bc2033'),
    (2,'adidas Adilette 22',2,45000,'Slides','#ded6c8'),
    (3,'adidas Campus 00s',1,125000,'Shoes','#adadad'),
    (4,'PUMA Leadcat 2.0',2,55000,'Slides','#192139'),
    (5,'Nike Air Max 90',1,165000,'Shoes','#eeeeee'),
    (6,'Nike Offcourt',2,39000,'Slides','#131313'),
    (7,'PUMA Suede Classic XXI',1,189900,'Shoes','#171717'),
    (8,'PUMA Shibui Cat',2,49000,'Slides','#e1dbca');
    INSERT INTO product_photos(product,style_code,filename) VALUES
    (1,'398846_02','398846_02.jpg'),
    (2,'IF3673','IF3673.jpg'),
    (3,'IH6738','IH6738.jpg'),
    (4,'384139_04','384139_04.jpg'),
    (5,'JF2382-100','JF2382-100.png'),
    (6,'BQ4639-001','BQ4639-001.png'),
    (7,'374915_12','374915_12.jpg'),
    (8,'385296_03','385296_03.jpg');
    -- First eight IDs correspond to EU 42. adidas Campus 00s is sold out.
    INSERT INTO variants(id,product,size,stock,minimum) VALUES
    (1,1,42,12,3),(2,2,42,4,3),(3,3,42,0,2),(4,4,42,6,2),
    (5,5,42,2,2),(6,6,42,7,3),(7,7,42,5,2),(8,8,42,4,2);
    INSERT INTO variants(product,size,stock,minimum)
     SELECT id,n,CASE WHEN id=3 THEN 0 ELSE 3+(id+n)%6 END,2
     FROM products CROSS JOIN (SELECT 39 AS n UNION ALL SELECT 40 UNION ALL SELECT 41 UNION ALL SELECT 43 UNION ALL SELECT 44) AS sizes ORDER BY id,n;
    INSERT INTO purchases(id,variant,qty) VALUES(1,3,10),(2,4,5);
    UPDATE purchases SET received=CURRENT_TIMESTAMP WHERE id=2;
    INSERT INTO promos VALUES('STRIDE10',10,1),('SPRING',20,0);
    INSERT INTO sales VALUES(1,2,'2026-10-01 10:30:00','STRIDE10',10),
    (2,3,'2026-10-02 11:20:00',NULL,0),(3,2,'2026-10-02 12:00:00',NULL,0);
    INSERT INTO sale_items VALUES(1,1,2,145000),(1,2,1,45000),(2,4,1,55000),(3,1,1,145000);
    INSERT INTO cart VALUES(2,1,1);
  END IF;
  COMMIT;
END$$
DELIMITER ;
CALL stride_seed_v1();

-- Add the photo collection without changing existing products.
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

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'Nike Air Force 1 ''07',1,749900,'Shoes','#fafafa'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='DD8959-100')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='Nike Air Force 1 ''07');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'DD8959-100','DD8959-100.png' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'adidas Adilette Aqua',2,219900,'Slides','#24252a'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='F35543')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='adidas Adilette Aqua');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'F35543','F35543.jpg' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'adidas Gazelle',1,799900,'Shoes','#2549b2'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='BB5478')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='adidas Gazelle');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'BB5478','BB5478.jpg' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'Nike Victori One',2,249900,'Slides','#1c2026'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='CN9675-003')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='Nike Victori One');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'CN9675-003','CN9675-003.png' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'adidas Samba OG',1,1099900,'Shoes','#edeae2'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='B75806')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='adidas Samba OG');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'B75806','B75806.jpg' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'Nike Calm',2,349900,'Slides','#262629'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='FD4116-001')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='Nike Calm');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'FD4116-001','FD4116-001.png' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'Nike Dunk Low Retro',1,849900,'Shoes','#171717'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='DD1391-102')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='Nike Dunk Low Retro');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'DD1391-102','DD1391-102.png' WHERE ROW_COUNT()=1;

INSERT INTO products(title,supplier,piastres,category,color)
SELECT 'adidas Adilette Comfort 2.0',2,279900,'Slides','#181b22'
WHERE NOT EXISTS (SELECT 1 FROM product_photos WHERE style_code='HP6999')
  AND NOT EXISTS (SELECT 1 FROM products WHERE title='adidas Adilette Comfort 2.0');
INSERT INTO product_photos(product,style_code,filename)
SELECT LAST_INSERT_ID(),'HP6999','HP6999.jpg' WHERE ROW_COUNT()=1;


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

-- Expected on first run: stride_store | 24 | 144 | 3 | 5015.00
SELECT DATABASE() AS database_name,
 (SELECT COUNT(*) FROM products) AS products,
 (SELECT COUNT(*) FROM variants) AS sizes_in_catalog,
 (SELECT COUNT(*) FROM sales) AS paid_orders,
 (SELECT ROUND(SUM(net)/100,2) FROM totals) AS sales_egp;
SELECT id,title,category,ROUND(piastres/100,2) AS price_egp FROM products ORDER BY id;

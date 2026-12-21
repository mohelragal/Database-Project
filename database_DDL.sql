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

-- =====================================================
-- Scrap Morph database (MySQL 8.0+ / MariaDB 10.5+)
-- Run in phpMyAdmin (Import) or: mysql -u root -p < scrapmorph.sql
-- =====================================================
DROP DATABASE IF EXISTS scrapmorph;
CREATE DATABASE scrapmorph CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE scrapmorph;

-- 1. USERS: one login table for buyers, sellers and admins
CREATE TABLE users (
    user_id        INT AUTO_INCREMENT PRIMARY KEY,
    email          VARCHAR(120) NOT NULL UNIQUE,
    password_hash  VARCHAR(255) NOT NULL,            -- store a bcrypt/argon2 hash, never the plain password
    role           ENUM('buyer','seller','admin') NOT NULL,
    phone          VARCHAR(15),
    is_active      BOOLEAN NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 2. BUYERS: name, age (via date of birth), address
CREATE TABLE buyers (
    buyer_id       INT AUTO_INCREMENT PRIMARY KEY,
    user_id        INT NOT NULL UNIQUE,
    full_name      VARCHAR(100) NOT NULL,
    date_of_birth  DATE NOT NULL,                     -- age is calculated from this (see v_buyer_details)
    address_line   VARCHAR(200) NOT NULL,
    city           VARCHAR(60)  NOT NULL,
    state          VARCHAR(60)  NOT NULL,
    pincode        CHAR(6)      NOT NULL,
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
    CONSTRAINT chk_buyer_pin CHECK (pincode REGEXP '^[0-9]{6}$')
);

-- 3. SELLERS: company details
CREATE TABLE sellers (
    seller_id      INT AUTO_INCREMENT PRIMARY KEY,
    user_id        INT NOT NULL UNIQUE,
    company_name   VARCHAR(120) NOT NULL,
    owner_name     VARCHAR(100) NOT NULL,
    gst_number     VARCHAR(15) UNIQUE,
    address_line   VARCHAR(200) NOT NULL,
    city           VARCHAR(60)  NOT NULL,
    state          VARCHAR(60)  NOT NULL,
    pincode        CHAR(6)      NOT NULL,
    is_verified    BOOLEAN NOT NULL DEFAULT FALSE,    -- shows the "Verified seller" badge
    FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
);

-- 4. METALS: master list of metal types
CREATE TABLE metals (
    metal_id       INT AUTO_INCREMENT PRIMARY KEY,
    metal_name     VARCHAR(50) NOT NULL UNIQUE,
    category       ENUM('ferrous','non-ferrous') NOT NULL
);

-- 5. LISTINGS: what sellers put on the marketplace (metal, quality, price)
CREATE TABLE listings (
    listing_id     INT AUTO_INCREMENT PRIMARY KEY,
    seller_id      INT NOT NULL,
    metal_id       INT NOT NULL,
    title          VARCHAR(120) NOT NULL,
    quality_grade  ENUM('A','B','C') NOT NULL,        -- A = best
    purity_percent DECIMAL(5,2),                       -- e.g. 99.50
    price_per_kg   DECIMAL(10,2) NOT NULL,
    quantity_kg    DECIMAL(12,2) NOT NULL,
    location_city  VARCHAR(60) NOT NULL,
    description    TEXT,
    status         ENUM('active','sold','removed') NOT NULL DEFAULT 'active',
    created_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (seller_id) REFERENCES sellers(seller_id) ON DELETE CASCADE,
    FOREIGN KEY (metal_id)  REFERENCES metals(metal_id),
    CONSTRAINT chk_price CHECK (price_per_kg > 0),
    CONSTRAINT chk_qty   CHECK (quantity_kg >= 0),
    INDEX idx_metal_status (metal_id, status),
    INDEX idx_city (location_city)
);

-- 6. ORDERS: a buyer's purchase
CREATE TABLE orders (
    order_id       INT AUTO_INCREMENT PRIMARY KEY,
    buyer_id       INT NOT NULL,
    order_date     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    delivery_address VARCHAR(255) NOT NULL,
    total_amount   DECIMAL(14,2) NOT NULL DEFAULT 0,
    status         ENUM('pending','confirmed','shipped','delivered','cancelled') NOT NULL DEFAULT 'pending',
    FOREIGN KEY (buyer_id) REFERENCES buyers(buyer_id)
);

-- 7. ORDER ITEMS: which listings are in each order (price is frozen at purchase time)
CREATE TABLE order_items (
    item_id        INT AUTO_INCREMENT PRIMARY KEY,
    order_id       INT NOT NULL,
    listing_id     INT NOT NULL,
    quantity_kg    DECIMAL(12,2) NOT NULL,
    price_per_kg   DECIMAL(10,2) NOT NULL,
    FOREIGN KEY (order_id)   REFERENCES orders(order_id) ON DELETE CASCADE,
    FOREIGN KEY (listing_id) REFERENCES listings(listing_id),
    CONSTRAINT chk_item_qty CHECK (quantity_kg > 0)
);

-- 8. PAYMENTS
CREATE TABLE payments (
    payment_id     INT AUTO_INCREMENT PRIMARY KEY,
    order_id       INT NOT NULL,
    amount         DECIMAL(14,2) NOT NULL,
    method         ENUM('upi','card','netbanking','bank_transfer') NOT NULL,
    status         ENUM('pending','paid','failed','refunded') NOT NULL DEFAULT 'pending',
    transaction_ref VARCHAR(60),
    paid_at        TIMESTAMP NULL,
    FOREIGN KEY (order_id) REFERENCES orders(order_id)
);

-- 9. REVIEWS: buyers rate sellers
CREATE TABLE reviews (
    review_id      INT AUTO_INCREMENT PRIMARY KEY,
    buyer_id       INT NOT NULL,
    seller_id      INT NOT NULL,
    rating         TINYINT NOT NULL,
    comment        VARCHAR(500),
    created_at     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (buyer_id)  REFERENCES buyers(buyer_id)   ON DELETE CASCADE,
    FOREIGN KEY (seller_id) REFERENCES sellers(seller_id) ON DELETE CASCADE,
    CONSTRAINT chk_rating CHECK (rating BETWEEN 1 AND 5),
    UNIQUE (buyer_id, seller_id)
);

-- =====================================================
-- VIEWS (ready-made queries the website can use)
-- =====================================================
CREATE VIEW v_buyer_details AS
SELECT b.buyer_id, b.full_name, u.email, u.phone,
       TIMESTAMPDIFF(YEAR, b.date_of_birth, CURDATE()) AS age,
       CONCAT_WS(', ', b.address_line, b.city, b.state, b.pincode) AS full_address
FROM buyers b JOIN users u ON u.user_id = b.user_id;

CREATE VIEW v_marketplace AS
SELECT l.listing_id, l.title, m.metal_name, s.company_name, s.is_verified,
       l.quality_grade, l.purity_percent, l.price_per_kg, l.quantity_kg, l.location_city,
       ROUND(AVG(r.rating),1) AS seller_rating
FROM listings l
JOIN metals  m ON m.metal_id  = l.metal_id
JOIN sellers s ON s.seller_id = l.seller_id
LEFT JOIN reviews r ON r.seller_id = s.seller_id
WHERE l.status = 'active' AND l.quantity_kg > 0
GROUP BY l.listing_id;

-- =====================================================
-- SAMPLE DATA (passwords are fake placeholders, not real hashes)
-- =====================================================
INSERT INTO metals (metal_name, category) VALUES
('Copper','non-ferrous'),('Aluminium','non-ferrous'),('Brass','non-ferrous'),
('Zinc','non-ferrous'),('Steel','ferrous'),('Iron','ferrous');

INSERT INTO users (email, password_hash, role, phone) VALUES
('ravi@buyer.com',   'HASH_PLACEHOLDER', 'buyer',  '9876543210'),
('meena@buyer.com',  'HASH_PLACEHOLDER', 'buyer',  '9876501234'),
('sri@srimetals.com','HASH_PLACEHOLDER', 'seller', '9444000111'),
('info@kumaralloys.com','HASH_PLACEHOLDER','seller','9444000222');

INSERT INTO buyers (user_id, full_name, date_of_birth, address_line, city, state, pincode) VALUES
(1,'Ravi Shankar','1990-05-14','12 Anna Salai','Chennai','Tamil Nadu','600002'),
(2,'Meena Iyer','1985-11-02','45 MG Road','Bengaluru','Karnataka','560001');

INSERT INTO sellers (user_id, company_name, owner_name, gst_number, address_line, city, state, pincode, is_verified) VALUES
(3,'Sri Metals','Srinivasan K','33ABCDE1234F1Z5','8 Industrial Estate','Chennai','Tamil Nadu','600032',TRUE),
(4,'Kumar Alloys','Kumar R','33PQRSX5678L1Z2','22 SIDCO Nagar','Coimbatore','Tamil Nadu','641021',TRUE);

INSERT INTO listings (seller_id, metal_id, title, quality_grade, purity_percent, price_per_kg, quantity_kg, location_city) VALUES
(1,1,'Copper Wire (Millberry)','A',99.90,705.00,500,'Chennai'),
(1,3,'Brass Turnings','B',62.00,448.00,300,'Chennai'),
(2,2,'Aluminium Extrusion','A',98.50,165.00,1200,'Coimbatore'),
(2,5,'Stainless Steel 304','A',NULL,118.00,2000,'Coimbatore');

INSERT INTO orders (buyer_id, delivery_address, total_amount, status) VALUES
(1,'12 Anna Salai, Chennai, 600002', 70500.00, 'confirmed');
INSERT INTO order_items (order_id, listing_id, quantity_kg, price_per_kg) VALUES (1,1,100,705.00);
INSERT INTO payments (order_id, amount, method, status, transaction_ref, paid_at) VALUES
(1,70500.00,'upi','paid','UPI123456789',NOW());
INSERT INTO reviews (buyer_id, seller_id, rating, comment) VALUES (1,1,5,'Good quality, on-time delivery');

-- =====================================================
-- USEFUL QUERIES
-- =====================================================
-- All buyers with age and address:
--   SELECT * FROM v_buyer_details;
-- Marketplace listings (what marketplace.html shows):
--   SELECT * FROM v_marketplace ORDER BY price_per_kg;
-- Search copper under Rs 800/kg in Chennai:
--   SELECT * FROM v_marketplace WHERE metal_name='Copper' AND price_per_kg<800 AND location_city='Chennai';
-- Sales per seller:
--   SELECT s.company_name, SUM(oi.quantity_kg*oi.price_per_kg) AS revenue
--   FROM order_items oi JOIN listings l USING(listing_id) JOIN sellers s USING(seller_id)
--   GROUP BY s.company_name;

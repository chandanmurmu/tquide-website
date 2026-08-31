-- TQuide MVP core schema (PostgreSQL)
-- Order/payment/delivery state are deliberately separate domains.

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TYPE user_role AS ENUM ('SUPER_ADMIN','OPERATIONS_ADMIN','VENDOR','RIDER');
CREATE TYPE user_status AS ENUM ('ACTIVE','SUSPENDED','PENDING');
CREATE TYPE order_status AS ENUM ('NEW','ACCEPTED','PREPARING','READY','ASSIGNED','RIDER_ACCEPTED','PICKED_UP','OUT_FOR_DELIVERY','DELIVERED','REJECTED','CANCELLED','FAILED_DELIVERY','REFUND_PENDING','REFUNDED');
CREATE TYPE payment_method AS ENUM ('COD','ONLINE');
CREATE TYPE payment_status AS ENUM ('PENDING','AUTHORIZED','PAID','FAILED','REFUND_PENDING','REFUNDED','PARTIALLY_REFUNDED');
CREATE TYPE delivery_status AS ENUM ('PENDING','ASSIGNED','ACCEPTED','AT_VENDOR','PICKED_UP','OUT_FOR_DELIVERY','ARRIVED','DELIVERED','FAILED','CANCELLED');
CREATE TYPE settlement_status AS ENUM ('PENDING','PROCESSING','SETTLED','ON_HOLD','FAILED');

CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  phone VARCHAR(32) UNIQUE,
  email VARCHAR(255) UNIQUE,
  password_hash TEXT,
  role user_role NOT NULL,
  status user_status NOT NULL DEFAULT 'PENDING',
  name VARCHAR(160),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE customers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  whatsapp_phone VARCHAR(32) NOT NULL UNIQUE,
  name VARCHAR(160),
  whatsapp_contact_id VARCHAR(160),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE vendors (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_user_id UUID NOT NULL REFERENCES users(id),
  name VARCHAR(200) NOT NULL,
  phone VARCHAR(32),
  status user_status NOT NULL DEFAULT 'PENDING',
  commission_rate NUMERIC(6,3) NOT NULL DEFAULT 0,
  latitude NUMERIC(10,7),
  longitude NUMERIC(10,7),
  address TEXT,
  opening_time TIME,
  closing_time TIME,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE categories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name VARCHAR(120) NOT NULL,
  slug VARCHAR(140) NOT NULL UNIQUE,
  active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  vendor_id UUID NOT NULL REFERENCES vendors(id) ON DELETE CASCADE,
  category_id UUID REFERENCES categories(id),
  name VARCHAR(200) NOT NULL,
  description TEXT,
  image_url TEXT,
  price NUMERIC(12,2) NOT NULL CHECK (price >= 0),
  active BOOLEAN NOT NULL DEFAULT TRUE,
  stock_quantity NUMERIC(12,3),
  stock_managed BOOLEAN NOT NULL DEFAULT FALSE,
  whatsapp_catalog_id VARCHAR(160),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE customer_addresses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
  label VARCHAR(80),
  recipient_name VARCHAR(160),
  phone VARCHAR(32),
  address_line TEXT NOT NULL,
  landmark TEXT,
  city VARCHAR(120),
  postal_code VARCHAR(20),
  latitude NUMERIC(10,7),
  longitude NUMERIC(10,7),
  is_default BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE orders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_number VARCHAR(40) NOT NULL UNIQUE,
  customer_id UUID NOT NULL REFERENCES customers(id),
  vendor_id UUID NOT NULL REFERENCES vendors(id),
  address_id UUID REFERENCES customer_addresses(id),
  status order_status NOT NULL DEFAULT 'NEW',
  currency CHAR(3) NOT NULL DEFAULT 'INR',
  subtotal NUMERIC(12,2) NOT NULL DEFAULT 0,
  delivery_fee NUMERIC(12,2) NOT NULL DEFAULT 0,
  discount NUMERIC(12,2) NOT NULL DEFAULT 0,
  tax NUMERIC(12,2) NOT NULL DEFAULT 0,
  total NUMERIC(12,2) NOT NULL DEFAULT 0,
  notes TEXT,
  source VARCHAR(40) NOT NULL DEFAULT 'WHATSAPP',
  idempotency_key VARCHAR(160) UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE order_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  product_id UUID NOT NULL REFERENCES products(id),
  product_name_snapshot VARCHAR(200) NOT NULL,
  unit_price_snapshot NUMERIC(12,2) NOT NULL,
  quantity NUMERIC(12,3) NOT NULL CHECK (quantity > 0),
  line_total NUMERIC(12,2) NOT NULL
);

CREATE TABLE order_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  actor_user_id UUID REFERENCES users(id),
  event_type VARCHAR(80) NOT NULL,
  from_status order_status,
  to_status order_status,
  reason TEXT,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE riders (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE REFERENCES users(id),
  vehicle_type VARCHAR(80),
  vehicle_number VARCHAR(80),
  online BOOLEAN NOT NULL DEFAULT FALSE,
  verified BOOLEAN NOT NULL DEFAULT FALSE,
  current_latitude NUMERIC(10,7),
  current_longitude NUMERIC(10,7),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE deliveries (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL UNIQUE REFERENCES orders(id) ON DELETE CASCADE,
  rider_id UUID REFERENCES riders(id),
  status delivery_status NOT NULL DEFAULT 'PENDING',
  pickup_at TIMESTAMPTZ,
  delivered_at TIMESTAMPTZ,
  delivery_otp_hash TEXT,
  otp_verified_at TIMESTAMPTZ,
  failure_reason TEXT,
  cod_expected NUMERIC(12,2) NOT NULL DEFAULT 0,
  cod_collected NUMERIC(12,2) NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL UNIQUE REFERENCES orders(id) ON DELETE CASCADE,
  method payment_method NOT NULL,
  status payment_status NOT NULL DEFAULT 'PENDING',
  amount NUMERIC(12,2) NOT NULL CHECK (amount >= 0),
  provider VARCHAR(80),
  provider_payment_id VARCHAR(200),
  idempotency_key VARCHAR(160) UNIQUE,
  paid_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE settlements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  vendor_id UUID REFERENCES vendors(id),
  rider_id UUID REFERENCES riders(id),
  order_id UUID REFERENCES orders(id),
  gross_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
  platform_commission NUMERIC(12,2) NOT NULL DEFAULT 0,
  rider_earning NUMERIC(12,2) NOT NULL DEFAULT 0,
  vendor_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
  status settlement_status NOT NULL DEFAULT 'PENDING',
  settled_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE whatsapp_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  provider_event_id VARCHAR(200) UNIQUE,
  event_type VARCHAR(120) NOT NULL,
  phone VARCHAR(32),
  payload JSONB NOT NULL,
  processed_at TIMESTAMPTZ,
  processing_error TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  customer_id UUID REFERENCES customers(id),
  user_id UUID REFERENCES users(id),
  order_id UUID REFERENCES orders(id),
  channel VARCHAR(40) NOT NULL,
  template_name VARCHAR(160),
  destination VARCHAR(200),
  status VARCHAR(40) NOT NULL DEFAULT 'PENDING',
  provider_message_id VARCHAR(200),
  payload JSONB NOT NULL DEFAULT '{}'::jsonb,
  sent_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_user_id UUID REFERENCES users(id),
  action VARCHAR(120) NOT NULL,
  entity_type VARCHAR(80) NOT NULL,
  entity_id UUID,
  before_data JSONB,
  after_data JSONB,
  ip_address INET,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_orders_vendor_status ON orders(vendor_id, status);
CREATE INDEX idx_orders_customer_created ON orders(customer_id, created_at DESC);
CREATE INDEX idx_deliveries_rider_status ON deliveries(rider_id, status);
CREATE INDEX idx_products_vendor_active ON products(vendor_id, active);
CREATE INDEX idx_order_events_order_created ON order_events(order_id, created_at);
CREATE INDEX idx_whatsapp_events_created ON whatsapp_events(created_at DESC);

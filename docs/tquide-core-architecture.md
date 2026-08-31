# TQuide Core Architecture

## Product model
TQuide is a multi-vendor commerce and delivery platform where the customer-facing ordering channel is WhatsApp Business. Vendors manage orders and catalogues in the Vendor Portal, riders manage deliveries in the Rider Portal, and operations are controlled from the Admin Panel.

## System flow

Customer → WhatsApp Business Catalogue/Chat → WhatsApp Business Platform → TQuide API → Order Engine → Vendor Portal → Rider Portal → Customer delivery/status updates.

## Roles

- **Super Admin**: full platform control, configuration, finance, users, vendors, riders, orders and audit logs.
- **Operations Admin**: orders, dispatch, vendors, riders and customer support; no high-risk platform configuration unless explicitly granted.
- **Vendor**: own store, catalogue, inventory/availability, orders and settlements.
- **Rider**: own availability, assigned deliveries, pickup/drop workflow, COD and earnings.
- **Customer**: represented by a WhatsApp identity/phone number and delivery addresses; no TQuide app required for MVP.

## Order state machine

`NEW → ACCEPTED → PREPARING → READY → ASSIGNED → RIDER_ACCEPTED → PICKED_UP → OUT_FOR_DELIVERY → DELIVERED`

Exceptional states:

- `REJECTED` — vendor rejects before preparation.
- `CANCELLED` — order cancelled according to cancellation rules.
- `FAILED_DELIVERY` — delivery attempt failed; may return to dispatch/retry.
- `REFUND_PENDING` / `REFUNDED` — payment reversal lifecycle when applicable.

Every transition must create an immutable order event containing actor, previous state, new state, timestamp and optional reason/metadata.

## Core modules

1. Identity & access
2. Customer management
3. Vendor/store management
4. Catalogue and categories
5. Inventory/availability
6. Orders and order items
7. Payments and COD
8. Dispatch and rider management
9. Delivery tracking and OTP
10. Commission and settlements
11. WhatsApp integration/webhooks
12. Notifications
13. Reporting
14. Audit logs
15. Platform settings

## Portal boundaries

### Admin Panel
Dashboard, orders, live dispatch, vendors, riders, customers, catalogue oversight, payments, COD reconciliation, commissions, settlements, reports, WhatsApp integration health, notifications and audit logs.

### Vendor Portal
Dashboard, incoming orders, order preparation, catalogue, product availability, store settings, sales and settlement history.

### Rider Portal
Availability, delivery queue, assigned job, vendor pickup, customer drop, navigation links, delivery OTP/proof, COD collection and earnings.

## WhatsApp integration

The WhatsApp Business Platform is the integration boundary. Incoming messages/events are received through a webhook and normalized into TQuide commands/events. Outbound status updates use approved WhatsApp message templates where required by WhatsApp policy/session rules.

The catalogue may remain managed in WhatsApp Business/Meta. TQuide should maintain a synchronized product/store representation so orders can be validated against current availability and pricing.

## Dispatch rules

Initial MVP dispatch should support manual assignment by Admin and automatic candidate ranking. Candidate ranking should consider rider availability, service area, current workload and distance/ETA. The dispatch service must never expose customer information to an unassigned rider.

## Payments

Support both online payment and COD. Payment state is separate from order state. Never infer successful payment from an order status. COD must record amount expected, amount collected, collector and reconciliation status.

## Security

- Role-based access control.
- Vendor isolation: vendors can access only their own stores/orders/products/settlements.
- Rider isolation: riders can access only assigned/eligible delivery information.
- Webhook signature verification and idempotency keys.
- Idempotent order creation and payment callbacks.
- Immutable audit trail for privileged actions.
- Secrets stored outside source control.

## Implementation sequence

1. PostgreSQL schema and migrations.
2. API contract and authentication/RBAC.
3. Order state machine and event log.
4. Admin operations APIs and panel.
5. Vendor APIs and portal.
6. Rider APIs and mobile-first portal.
7. WhatsApp webhook/outbound messaging integration.
8. Payments/COD and settlement reconciliation.
9. Observability, automated tests and production deployment.

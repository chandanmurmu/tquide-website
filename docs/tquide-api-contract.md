# TQuide API Contract — MVP

Base path: `/api/v1`

## Auth

- `POST /auth/login`
- `POST /auth/refresh`
- `POST /auth/logout`
- `GET /me`

## Admin

- `GET /admin/dashboard`
- `GET /admin/orders`
- `POST /admin/orders/:id/assign-rider`
- `POST /admin/orders/:id/cancel`
- `GET /admin/vendors`
- `POST /admin/vendors/:id/approve`
- `GET /admin/riders`
- `POST /admin/riders/:id/verify`
- `GET /admin/settlements`
- `GET /admin/reports/orders`

## Vendor

- `GET /vendor/dashboard`
- `GET /vendor/orders`
- `POST /vendor/orders/:id/accept`
- `POST /vendor/orders/:id/reject`
- `POST /vendor/orders/:id/preparing`
- `POST /vendor/orders/:id/ready`
- `GET /vendor/products`
- `POST /vendor/products`
- `PATCH /vendor/products/:id`
- `GET /vendor/settlements`

## Rider

- `GET /rider/dashboard`
- `POST /rider/availability`
- `GET /rider/deliveries`
- `POST /rider/deliveries/:id/accept`
- `POST /rider/deliveries/:id/at-vendor`
- `POST /rider/deliveries/:id/picked-up`
- `POST /rider/deliveries/:id/out-for-delivery`
- `POST /rider/deliveries/:id/delivered`
- `POST /rider/deliveries/:id/verify-otp`
- `GET /rider/earnings`

## WhatsApp

- `GET /webhooks/whatsapp` — webhook verification.
- `POST /webhooks/whatsapp` — inbound messages/events.
- `POST /integrations/whatsapp/messages` — internal outbound message command.
- `POST /integrations/whatsapp/catalog/sync` — catalogue sync command.

## Orders

Order creation must accept an idempotency key. The service validates vendor, product, price, availability and delivery address before creating the order. Order status changes are only allowed through the state machine and always append an `order_events` record.

## Error format

```json
{
  "error": {
    "code": "ORDER_INVALID_STATE",
    "message": "Order cannot move from READY to DELIVERED",
    "request_id": "..."
  }
}
```

## Non-negotiable rules

- Vendor endpoints are tenant-scoped.
- Rider endpoints are assignment-scoped.
- Admin endpoints are role-scoped.
- Webhooks are signature-verified and idempotent.
- Payment callbacks are idempotent and do not directly mutate unrelated order state.

# Nishan API Documentation

## Base URL

```
http://localhost:3000/api
```

## Authentication

معظم endpoints تتطلب Authorization header:

```
Authorization: Bearer <token>
```

Token يتم الحصول عليه من `/auth/register` أو `/auth/login`

---

## Endpoints

### Health Check

#### GET `/health`

فحص حالة API

**Request:**
```http
GET /api/health
```

**Response:**
```json
{
  "status": "ok",
  "message": "Nishan API is running"
}
```

---

## Authentication Endpoints

### Register

#### POST `/auth/register`

تسجيل مستخدم جديد

**Request:**
```http
POST /api/auth/register
Content-Type: application/json

{
  "username": "ali",
  "password": "123456",
  "email": "ali@example.com"  // optional
}
```

**Response (Success):**
```json
{
  "status": "success",
  "token": "demo-1-a1b2c3d4e5f6",
  "user": {
    "id": 1,
    "username": "ali",
    "email": "ali@example.com",
    "balance": 0.0,
    "points": 0,
    "is_admin": false
  }
}
```

**Response (Error):**
```json
{
  "status": "error",
  "message": "Username already exists"
}
```

---

### Login

#### POST `/auth/login`

تسجيل دخول مستخدم

**Request:**
```http
POST /api/auth/login
Content-Type: application/json

{
  "username": "demo_user",
  "password": "demo123"
}
```

**Response (Success):**
```json
{
  "status": "success",
  "token": "demo-1-a1b2c3d4e5f6",
  "user": {
    "id": 1,
    "username": "demo_user",
    "email": "demo@nishan.app",
    "balance": 10.0,
    "points": 25,
    "is_admin": false
  }
}
```

**Response (Error):**
```json
{
  "status": "error",
  "message": "Invalid credentials"
}
```

---

### Guest Mode

#### POST `/auth/guest`

الدخول كزائر (read-only)

**Request:**
```http
POST /api/auth/guest
```

**Response:**
```json
{
  "status": "success",
  "mode": "guest",
  "message": "Guest mode enabled - read-only access"
}
```

---

## User Endpoints

### Get Profile

#### GET `/user/profile`

الحصول على بيانات المستخدم الحالي

**Request:**
```http
GET /api/user/profile
Authorization: Bearer demo-1-a1b2c3d4e5f6
```

**Response:**
```json
{
  "id": 1,
  "username": "demo_user",
  "email": "demo@nishan.app",
  "balance": 10.0,
  "points": 25,
  "is_admin": false,
  "created_at": "2025-11-23T10:00:00Z",
  "last_login": "2025-11-23T12:00:00Z"
}
```

---

### Update User

#### POST `/user/update`

تحديث رصيد/نقاط المستخدم

**Request:**
```http
POST /api/user/update
Authorization: Bearer demo-1-a1b2c3d4e5f6
Content-Type: application/json

{
  "points_delta": 10,      // optional
  "balance_delta": -1.0    // optional
}
```

**Response:**
```json
{
  "id": 1,
  "username": "demo_user",
  "email": "demo@nishan.app",
  "balance": 9.0,
  "points": 35,
  "is_admin": false,
  "created_at": "2025-11-23T10:00:00Z",
  "last_login": "2025-11-23T12:00:00Z"
}
```

---

## Games Endpoints

### Get Games

#### GET `/games`

الحصول على قائمة الألعاب

**Request:**
```http
GET /api/games
```

**Response:**
```json
[
  {
    "id": "ff",
    "name": "Free Fire",
    "icon_path": "assets/games/freefire.png",
    "created_at": "2025-11-23T10:00:00Z"
  },
  {
    "id": "pubg",
    "name": "PUBG Mobile",
    "icon_path": "assets/games/pubg.png",
    "created_at": "2025-11-23T10:00:00Z"
  }
]
```

---

## Transactions Endpoints

### Get Transactions

#### GET `/transactions`

الحصول على سجل معاملات المستخدم

**Request:**
```http
GET /api/transactions
Authorization: Bearer demo-1-a1b2c3d4e5f6
```

**Response:**
```json
[
  {
    "id": 1,
    "user": 1,
    "username": "demo_user",
    "game": "ff",
    "game_name": "Free Fire",
    "game_icon": "assets/games/freefire.png",
    "player_identifier": "123456789",
    "amount": 1.0,
    "status": "Completed",
    "provider_response": "Mock topup successful for player 123456789",
    "created_at": "2025-11-23T12:00:00Z"
  }
]
```

---

### Create Transaction

#### POST `/transactions/create`

إنشاء عملية شحن جديدة

**Request:**
```http
POST /api/transactions/create
Authorization: Bearer demo-1-a1b2c3d4e5f6
Content-Type: application/json

{
  "game_id": "ff",
  "player_identifier": "123456789",
  "amount": 1.0
}
```

**Response (Success):**
```json
{
  "status": "success",
  "message": "Topup completed successfully",
  "transaction": {
    "id": 2,
    "game_id": "ff",
    "game_name": "Free Fire",
    "player_identifier": "123456789",
    "amount": 1.0,
    "status": "Completed",
    "created_at": "2025-11-23T12:30:00Z"
  },
  "new_balance": 9.0
}
```

**Response (Error - Insufficient Funds):**
```json
{
  "status": "error",
  "message": "Insufficient funds",
  "transaction_id": 3
}
```

---

## Rewards Endpoints

### Watch Ad

#### POST `/rewards/watch-ad`

مشاهدة إعلان والحصول على نقطة

**Request:**
```http
POST /api/rewards/watch-ad
Authorization: Bearer demo-1-a1b2c3d4e5f6
```

**Response (Success):**
```json
{
  "status": "success",
  "message": "Ad watched successfully",
  "points": 26,
  "today_count": 1,
  "max_ads": 5
}
```

**Response (Error - Limit Reached):**
```json
{
  "status": "error",
  "message": "Daily limit reached (5 ads per day)",
  "today_count": 5,
  "max_ads": 5
}
```

---

### Convert Points

#### POST `/rewards/convert`

تحويل نقاط إلى رصيد

**Request:**
```http
POST /api/rewards/convert
Authorization: Bearer demo-1-a1b2c3d4e5f6
Content-Type: application/json

{
  "points": 100
}
```

**Response (Success):**
```json
{
  "status": "success",
  "message": "Converted 100 points to $1.0",
  "new_points": 0,
  "new_balance": 11.0
}
```

**Response (Error):**
```json
{
  "status": "error",
  "message": "Insufficient points. Need 100, have 25"
}
```

---

## Debug Endpoints

### Get System State

#### GET `/debug/state`

الحصول على حالة النظام (للمدير فقط)

**Request:**
```http
GET /api/debug/state
Authorization: Bearer admin-token
```

**Response:**
```json
{
  "total_users": 2,
  "total_games": 8,
  "total_transactions": 10,
  "today_transactions": 3,
  "completed_transactions": 7,
  "failed_transactions": 3,
  "total_balance": 110.0,
  "total_points": 25
}
```

---

## Error Responses

### 400 Bad Request
```json
{
  "status": "error",
  "message": "game_id and amount required"
}
```

### 401 Unauthorized
```json
{
  "status": "error",
  "message": "Unauthorized"
}
```

### 403 Forbidden
```json
{
  "status": "error",
  "message": "Admin access required"
}
```

### 404 Not Found
```json
{
  "status": "error",
  "message": "Game not found"
}
```

---

## Status Codes

| Code | Description |
|------|-------------|
| 200 | Success |
| 400 | Bad Request |
| 401 | Unauthorized |
| 403 | Forbidden |
| 404 | Not Found |
| 500 | Internal Server Error |

---

## Transaction Statuses

| Status | Description |
|--------|-------------|
| `Pending` | قيد المعالجة |
| `Completed` | مكتملة بنجاح |
| `Failed` | فاشلة |

---

## Testing with cURL

### Register
```bash
curl -X POST http://localhost:3000/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{"username":"test","password":"test123"}'
```

### Login
```bash
curl -X POST http://localhost:3000/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username":"demo_user","password":"demo123"}'
```

### Get Profile
```bash
curl -X GET http://localhost:3000/api/user/profile \
  -H "Authorization: Bearer demo-1-a1b2c3d4e5f6"
```

### Get Games
```bash
curl -X GET http://localhost:3000/api/games
```

### Create Transaction
```bash
curl -X POST http://localhost:3000/api/transactions/create \
  -H "Authorization: Bearer demo-1-a1b2c3d4e5f6" \
  -H "Content-Type: application/json" \
  -d '{"game_id":"ff","player_identifier":"123456","amount":1.0}'
```

### Watch Ad
```bash
curl -X POST http://localhost:3000/api/rewards/watch-ad \
  -H "Authorization: Bearer demo-1-a1b2c3d4e5f6"
```

---

## Rate Limiting

حالياً لا يوجد rate limiting في النسخة التجريبية.

للإنتاج، يُنصح بإضافة:
- 100 requests/minute per IP
- 1000 requests/hour per user

---

## Notes

- جميع التواريخ بصيغة ISO 8601
- جميع المبالغ بالدولار الأمريكي
- Token صالح حتى logout
- Guest mode لا يحتاج token

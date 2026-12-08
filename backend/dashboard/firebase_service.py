import os
import json
import firebase_admin
from firebase_admin import credentials, messaging
from django.conf import settings


def init_firebase():
    if not firebase_admin._apps:
        env_json = os.environ.get('FIREBASE_CREDENTIALS_JSON', '').strip()
        if env_json:
            cred = credentials.Certificate(json.loads(env_json))
            firebase_admin.initialize_app(cred)
            print("Firebase Admin SDK initialized from FIREBASE_CREDENTIALS_JSON.")
            return
        cred_path = os.path.join(settings.BASE_DIR, 'firebase-credentials.json')
        if os.path.exists(cred_path):
            cred = credentials.Certificate(cred_path)
            firebase_admin.initialize_app(cred)
            print("Firebase Admin SDK initialized successfully.")
        else:
            print(f"Firebase credentials not found at {cred_path}")

def send_push_notification(fcm_token, title, body, data=None):
    if not fcm_token:
        return False
        
    try:
        init_firebase()
        
        payload_data = data if data else {}
        # Convert all values to string for FCM data payload requirements
        for k in payload_data.keys():
            payload_data[k] = str(payload_data[k])
            
        payload_data['title'] = str(title)
        payload_data['body'] = str(body)
        
        message = messaging.Message(
            notification=messaging.Notification(
                title=str(title),
                body=str(body),
            ),
            data=payload_data,
            token=fcm_token,
            android=messaging.AndroidConfig(
                priority='high',
                notification=messaging.AndroidNotification(
                    sound='default',
                ),
            ),
            apns=messaging.APNSConfig(
                payload=messaging.APNSPayload(
                    aps=messaging.Aps(
                        sound='default',
                    ),
                ),
            ),
        )

        response = messaging.send(message)
        print('Successfully sent message:', response)
        return True
    except Exception as e:
        print('Error sending message:', str(e))
        return False

def update_transaction_status_in_firestore(tx_id, new_status, delivery_code=None, provider_response=None):
    try:
        init_firebase()
        from firebase_admin import firestore
        db = firestore.client()
        
        # Frontend maps Failed to rejected and Completed to completed
        fs_status = 'rejected' if new_status in ['Failed', 'rejected'] else 'completed' if new_status in ['Completed', 'completed'] else 'pending'
        
        updates = {
            'status': fs_status,
            'deliveryCode': delivery_code.strip() if (delivery_code and delivery_code.strip()) else "",
            'providerResponse': provider_response.strip() if (provider_response and provider_response.strip()) else ""
        }
            
        docs = db.collection('requests').where('transactionId', '==', str(tx_id)).get()
        for doc in docs:
            doc.reference.update(updates)
            print(f"Updated firestore doc {doc.id} for tx {tx_id} to {fs_status}")
        return True
    except Exception as e:
        print("Error updating firestore:", e)
        return False

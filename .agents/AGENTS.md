# Rules for Internet and Resource Optimization

- **Minimal Context**: Only read files when absolutely necessary. When reading, request the narrowest possible line range (e.g. 10-20 lines) instead of full files.
- **No Unused Files**: Ask the user to close files in their editor that are not currently being edited to prevent them from being sent in the metadata payload.
- **No Web Searches**: Rely on local code analysis and direct configuration instead of general web searches unless explicitly requested.
- **Ultra-concise Responses**: Keep explanations short, clear, and direct to reduce history size.

# Project Context & Current State

- **App Name**: Nishan App (نيشان)
- **Tech Stack**: Django (Backend) + Flutter (Frontend)
- **Mega Center Integration**: 
  - Integrated in `backend/api/services/mega_center_service.py`.
  - Credentials in `backend/config.json`.
  - Automates top-ups (`neworder`), status checks (`orderstatus`), and balance checks.
  - Plugs into `topup_service.py` (instantly completes cards and refunds points if failed).
- **Recent Updates**:
  - Restored original package card layout design (`BoxFit.cover` stack view).
  - Fixed bottom scrolling clearance spacer.
  - Wrapped Firestore listener in `TopupReceiptDialog` in `try-catch` to prevent app crashing when offline/uninitialized.
  - Added user points check inside the bottom sheet confirm button to show the error SnackBar in the correct context before closing.
- **Next Steps**: Server deployment, real ads setup, production bundle generation.

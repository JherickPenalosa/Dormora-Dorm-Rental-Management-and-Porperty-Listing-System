# Dormora mobile development

Start the existing Windows backend from the repository root in PowerShell.

    cd backend
    .\.venv\Scripts\python.exe -m app.local_functionality_runner

In a second terminal from the repository root, check the API and run Android.

    cd mobile
    flutter pub get
    dart run tool/check_connection.dart
    .\run-local.ps1

Connect one authorized Android phone with USB debugging enabled. For multiple
devices, pass an adb serial as the script argument. The script forwards port
8100 and loads only the public reCAPTCHA v2 site key from frontend/.env.local.
The debug WebView loads the Google challenge with a localhost base URL. The
native development HTTP client supplies the matching local Origin header.
Keep the backend on loopback. Remove forwarding when finished.

    & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" reverse --remove tcp:8100

For Chrome stop React first to free localhost port 5173, then run from mobile.

    .\run-local.ps1 chrome

Plain flutter run omits the public key. Never pass backend secrets to Flutter.
Use a test account with an inbox you control. Login requests can send actual
email and count toward server limits. Complete CAPTCHA, enter the email code,
check the server-confirmed username and role, then sign out before closing.

## Session checks

After installing the secure storage plugin, stop and rerun the app once.
Native builds save the session cookie and deadline in platform secure storage.
Registration, recovery and pending login cookies stay in memory. Chrome manages
its own cookies. Use the same test environment when reopening the app.

1. Sign in and confirm the welcome screen matches the role returned by FastAPI.
   Admins open a read-only security dashboard. Its 24-hour report refreshes
   every minute while visible. Events supports event codes, username, exact IP
   and Manila date/time filters. Users and Listings support search and paging.
   Open Account to refresh the session or sign out. Report refreshes do
   not renew the session.

   Renters and owners can open Settings from Account. Renters can also
   tap their avatar and use Back to return to the current screen.
   Settings lets you choose a theme, read the Privacy Notice and hide your
   username and session times on this screen. Check session verifies access
   without extending it. Only Refresh session renews the deadline.
   Changing your password signs you out on all devices. If the outcome is
   uncertain, try signing in with the new password before submitting again.

   The owner dashboard shows listings, room allocation,
   active tenants and rent totals. Pull down to reload without renewing the session.
   Use Account to renew or sign out.
   Under Properties, search and filter your listings or add a draft. Select
   3–8 JPEG, PNG or WebP photos (5 MB maximum each). The first is the cover.
   Editing preserves existing photos. Publishing a draft makes it visible to
   renters. Use test listings only. Archived listings are read-only.
   In Inquiries, search by property or renter username and filter by status.
   Owners can reply to pending or accepted inquiries. Confirming acceptance
   leaves room assignment and billing unchanged. Rejection closes the thread.
   In Tenants, search current and past records or expand Ready to assign.
   Choose an eligible renter, enter the room and move-in date, then review
   rent and the monthly due day. Assignment reserves the room immediately,
   including future move-ins. Confirming End tenancy releases the room.
   Both actions update the shared database. Use test accounts for practice.
   Open Rent (receipt icon) for Rent Records. Create a full monthly charge
   for an active tenancy or search the ledger by tenant, room, property or
   month. Choose Record payment on an outstanding charge and review the
   amount, method and Manila date before confirming. This records money
   already received outside Dormora. Partial payments are supported.
   If a submission is unconfirmed, refresh the ledger and check that charge's
   Payment history before trying again to avoid recording it twice.
   On the renter dashboard, use Account to refresh the session or sign out.
   Pull down to reload data without extending the session. The bell checks
   inquiry decisions, recent replies and rent updates when opened. Read status
   is local to the device. Explore supports searching by name or address,
   filtering available rooms, sorting, and browsing authenticated listing photos.
   Sending an inquiry writes a real request visible to the property owner. Use
   test accounts and listings. In Inbox, search by property or address and
   filter by status. Replies are visible to the owner. Only pending inquiries
   can be withdrawn. Confirming withdrawal closes the conversation.
   Rental shows your current assignment, agreed terms and previous stays.
   Rent Payments shows owner-recorded charges and balances. Search by room,
   property, month or charge ID, filter by status and sort by month or balance.
   Totals cover all loaded charges. Rental and payments remain read-only.
   In Payment History, tap the billing month to switch charges and review
   individual amounts, dates, methods and notes recorded by the owner.
2. Close and reopen the app while the session is valid. Startup and return from
   the background verify the session with GET /api/auth/me. An offline check
   hides the workspace. Reconnect and retry verification.
3. Select Refresh session to renew the idle deadline. Background checks do
   not renew it. Let the countdown expire to test automatic exit.
4. Sign out while connected and reopen the app to check that it stays signed out.
   Returning to sign in after a connection error does not revoke a server session.

## Registration and recovery

Registration works in local debug mode for renters and property owners.
Use fictional profile details and security answers with an inbox you control.
Submission writes to the local database and sends a real verification code.
Keep registration open until verified, then log in separately. Leaving the
registration screen on native devices discards the pending cookie.
For password recovery, open Log In and choose Forgot password. Enter your
username, complete CAPTCHA, select a question you answered during registration,
and confirm the answer. Verify the latest email code, then set a new password.
Use a test account only. A successful reset revokes existing sessions.
Keep the app open throughout recovery so the temporary cookies remain available.

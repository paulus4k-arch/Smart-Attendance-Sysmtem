# USTED SMART ATTENDANCE — Setup Guide
## BSc Entrepreneurship Education, Level 100
Department: Business Education
Roster: 25 students supplied by the project owner.

## Included
- `index.html` — student attendance portal.
- `admin.html` — separate administrator dashboard.
- `app.js`, `admin.js`, `style.css` — application behaviour and design.
- `roster.json` — readable copy of the 25-student roster (the database roster is seeded by SQL).
- `config.js` — Supabase project URL and publishable key placeholder.
- `supabase_setup.sql` — tables, roster import, RLS, geofence validation and private selfie storage.
- `netlify.toml` — static hosting configuration.

## SECURITY — IMPORTANT
The `sb_secret_...` key previously pasted into chat is a privileged secret. Rotate/revoke it in Supabase before deployment. It is deliberately NOT included in this ZIP.
Only the Supabase Project URL and `sb_publishable_...` key belong in `config.js`.
Never publish a service-role or `sb_secret_...` key in GitHub, Netlify, HTML or JavaScript.

## Step 1 — Rotate the exposed Supabase secret
1. Open the Supabase project.
2. Go to Project Settings → API Keys (or API).
3. Revoke/rotate the exposed secret key.
4. Keep the new secret private. This website does not need it.

## Step 2 — Configure the publishable key
1. Open `config.js` in Notepad.
2. Replace `PASTE_YOUR_ROTATED_OR_CURRENT_PUBLISHABLE_KEY_HERE` with the project's `sb_publishable_...` key.
3. Save the file.
The project URL is already inserted.

## Step 3 — Create the database
1. Open Supabase Dashboard → SQL Editor → New query.
2. Open `supabase_setup.sql` from this ZIP.
3. Copy the entire SQL script and paste it into the SQL Editor.
4. Click Run. Wait for successful completion.
5. Open Table Editor and confirm the `attendance_students` table contains 25 rows.

## Step 4 — Create your administrator account
Do not send your password to anyone and do not put it in this ZIP.
1. Supabase → Authentication → Users → Add user.
2. Enter the administrator email and create a strong password.
3. Confirm/create the user.
4. Copy the user's UUID from the Authentication Users list.
5. Open SQL Editor and run this command, replacing the two placeholders:
   `insert into public.attendance_admins(user_id,email) values ('PASTE-AUTH-USER-UUID-HERE','YOUR-ADMIN-EMAIL-HERE') on conflict(user_id) do nothing;`
6. You can now sign in at your website's `admin.html` page using that email and password.

## Step 5 — Test locally (optional)
Open the folder in VS Code or use a local static server. Camera and geolocation generally require HTTPS or localhost. Netlify provides HTTPS.

## Step 6 — Upload to GitHub
1. Sign in to GitHub and create a new repository, e.g. `usted-smart-attendance`.
2. Upload the contents of this folder (not the ZIP itself) to the repository.
3. Confirm `config.js` contains only the project URL and publishable key.
4. Do not upload secret keys or administrator passwords.

## Step 7 — Deploy with Netlify
1. Sign in to Netlify.
2. Choose Add new site → Import an existing project.
3. Connect GitHub and select `usted-smart-attendance`.
4. Build command: leave blank.
5. Publish directory: `.` (the repository root).
6. Deploy. Netlify will provide the HTTPS website URL.
7. Share the main website URL with students. Share `/admin.html` only with administrators.

## Step 8 — Create an attendance session
1. Open `/admin.html` and sign in.
2. In Session Management, enter a session title and venue name.
3. Stand at the actual attendance venue and click “Use this device's location”.
4. Confirm the latitude and longitude are correct. Set an appropriate radius (start with 100–150 metres, then adjust after testing).
5. Click “Open attendance session”.
6. Students can now check in.

## Step 9 — Student attendance
1. Student opens the public website over HTTPS.
2. Enters their complete 10-digit index number.
3. The name and programme are retrieved from the approved roster.
4. Student allows location access and camera access.
5. Student takes a selfie and submits.
6. The server checks the active session, location radius and duplicate attendance.
7. The record and selfie are saved. The student sees a confirmation.

## Step 10 — Administrator review
1. Open `/admin.html`.
2. Search/filter the attendance records.
3. Use View to open a private, temporary selfie link.
4. Export CSV to open the attendance list in Excel.
5. Close the session when attendance ends.

## Important limitations and operating notes
- The browser must be served over HTTPS for camera and location permissions (Netlify is HTTPS).
- Students need to allow camera and location permissions and enable device location.
- Geolocation accuracy depends on the student's device and environment. A 150 m radius is only a starting point; test it at the actual venue.
- A selfie is an attendance photo, not biometric face recognition or liveness detection. An administrator should review unusual records.
- Since the student workflow uses an index number without a student password/OTP, an index number alone is not strong identity proof. The selfie and location are supporting evidence, not a guarantee against impersonation.
- This initial version contains only the 25 supplied students and does not yet include other departments/programmes.
- This is a first deployable implementation; test with a small group and verify database records, geofence behaviour, and selfie storage before official use.

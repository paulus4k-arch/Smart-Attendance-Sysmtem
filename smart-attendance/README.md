# Smart attendance: setup steps (use a computer)

## 1. Supabase (database)
1. Open your project, then SQL Editor, New query.
2. Paste everything from supabase.sql and press Run. This saves the 25 students.
3. Settings > API Keys: create a NEW secret key and delete the old one, because the old one was shared in a chat.

## 2. GitHub (code)
1. Unzip this file.
2. On github.com: New repository, set it to **Private** (supabase.sql holds student names).
3. "uploading an existing file": drag in everything INSIDE the folder (public, netlify, netlify.toml, supabase.sql, README.md). Commit.

## 3. Netlify (website)
1. Add new project > Import an existing project > GitHub > choose the repository.
2. Leave the build command empty. Deploy.
3. Project configuration > Environment variables, add:
   - SUPABASE_URL = your project URL, e.g. https://xxxx.supabase.co
   - SUPABASE_SECRET_KEY = the new secret key
   - ADMIN_EMAIL = your email
   - ADMIN_PASSWORD = a long password used nowhere else
4. Deploys > Trigger deploy > Deploy project.

## 4. Use it
1. Open https://YOUR-SITE.netlify.app/admin.html and log in.
2. Type the course, press Create QR code, and project it.
3. Students scan, enter their index number, allow location and camera. The selfie is taken after 3 seconds.
4. Check the selfies against the people in class, then download the CSV and Close class.

## Good to know
- The selfie is not face recognition. You do the verification by looking at it.
- Location can be faked, and indoor GPS can be inaccurate. Untick "near me" if real students are rejected.
- Tell students their photo and location are recorded, and delete old classes' data when no longer needed (Supabase > Table Editor > sessions).

## If something fails
- "Server problem": check the four variables, redeploy, and confirm the SQL ran (Netlify > Logs > Functions).

BUSINESS EDUCATION SMART ATTENDANCE — FIRST SETUP

This ZIP is preloaded with the 25 supplied Level 100 BSc Entrepreneurship Education students. It is a deployable starter package, but it is NOT connected to your Supabase account until you complete the steps below.

1. Create a Supabase project at https://supabase.com.
2. In Supabase > Project Settings > API, copy Project URL and publishable/anon key.
3. Open config.js and replace YOUR_SUPABASE_PROJECT_URL and YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY. Never use a service_role/secret key in browser code.
4. In Supabase > SQL Editor, run the entire supabase_setup.sql file.
5. In Supabase > Table Editor > students, import students_level100.csv. Confirm 25 rows.
6. In Supabase > Authentication > Users, create an administrator with your own email and a strong password.
7. Copy that user's UUID. In SQL Editor run:
   insert into public.admin_users(user_id) values ('353d7ca5-a996-4134-9146-3b30ccec4839');
   Do not send or hardcode your password.
8. Deploy index.html and config.js to Netlify: https://app.netlify.com/drop (drag the folder or its contents). The website needs HTTPS for GPS and camera.
9. Open the Netlify link > Administrator > sign in.
10. Create an attendance session. Enter the exact classroom GPS latitude/longitude, course details, start and closing times, and radius. Do not guess venue coordinates.
11. Students enter their index number, choose the open session, verify GPS, take selfie, and submit.

STUDENT GROUP INCLUDED:
Department: Business Education
Programme: BSc Entrepreneurship Education
Level: 100
Academic year: 2026/2027
Count: 25

IMPORTANT:
- This version implements student lookup, GPS radius validation on the database, selfie upload, duplicate prevention, administrator sign-in, session creation/closing, attendance viewing and CSV export.
- It does not implement facial recognition; a selfie is a captured photograph only.
- GPS is a proximity check and cannot fully prevent spoofed GPS locations.
- Students' photographs and location data are personal information. Restrict administrator access and obtain appropriate notice/consent.
- Use current Supabase free-tier limits and secure your project.
- Additional programmes and levels can be added later in the students table. The current attendance session interface is set to Level 100.
- If SQL policies already exist and SQL reports duplicate policy names, inspect the policies before rerunning; this setup is intended for a new Supabase project.

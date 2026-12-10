# GOD-SPEED

Faculty course files, course outcomes, CO/PO attainment and timetable. Flutter, for Android and web.

Without server keys the app runs in **offline demo mode** (data stays on the device):
`admin` / `admin123`, `hod` / `hod123` and `teacher` / `teacher@123`.

## Who can do what
- **Admin (there can be several):** adds departments, other admins, HODs and teachers; edits permissions and deletes logins (not their own). Only an admin can add an admin.
- **HOD (one per department):** adds and deletes teachers, creates the department's subjects and academic years, adds course file items, uploads items 1–3 and the outcomes (every teacher of the department can read items 1–3, in any subject), uploads the timetable Excel.
- **Teacher:** chooses subjects the HOD created, uploads/edits/deletes documents on the other items, enters marks. Teachers cannot change the timetable.
- The HOD can read what teachers upload but not change it. A HOD can also teach subjects.
- **Academic year:** Profile > Academic year. The latest is the default; old years stay readable. Admin/HOD create a new year (optionally carrying over subjects, item index and outcomes).

## A. Get the Android app (nothing to install on a computer)
1. Create a GitHub repository, for example `god-speed`.
2. Upload everything in this folder, **including the hidden `.github` folder**.
   Easiest with GitHub Desktop: add this folder, commit, publish. The branch must be `main`.
3. Open the repository > **Actions** > "Build GOD-SPEED" and wait for it to finish (about 10 minutes).
4. Open that run and download **GOD-SPEED-apk** under Artifacts. Unzip it.
5. Copy `app-release.apk` to your phone, open it, and allow "install unknown apps".
   To install a newer build, uninstall the old one first (each build is signed with a new test key).

Red cross instead of a green tick? Open the failed step, copy the error and send it to Claude.

## B. Shared online database (Supabase, free tier)
1. Create a project at supabase.com.
2. SQL Editor: run `supabase/schema.sql`.
3. Authentication > Sign In / Providers > Email: keep sign-ups **on**, turn **"Confirm email" off**.
4. Follow the steps inside `supabase/first_admin.sql` (creates the admin login; the admin then adds HODs inside the app).
5. Project Settings > API: copy the **Project URL** and the **anon / publishable** key.
   Never put the `service_role` / secret key in the app.
6. GitHub > Settings > Secrets and variables > Actions > **Variables**: add `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
7. Run the Actions workflow again.

If creating a teacher fails with "email address is invalid", change `godspeed.app` to a domain you
own in `lib/backend/supabase_backend.dart`, `supabase/schema.sql` and the admin email.

## C. Web version (Vercel)
1. vercel.com > Add New > Project > import the GitHub repository.
2. Add environment variables `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
3. Deploy. `vercel.json` handles the Flutter build. A custom domain is added under Settings > Domains.

## Running on your own computer (optional)
Install Flutter 3.50.1, then:

    flutter create . --platforms=android,web --project-name god_speed
    rm -f test/widget_test.dart
    flutter pub get
    flutter test
    flutter run

For a phone build use `bash scripts/prepare_android.sh` first (adds the internet permission).

## Importing data (.xlsx or .csv)
- **Marks:** the department CO-PO workbook, or a Google Forms response sheet with a `Name` column.
- **Board results:** `Name` and `Grade` columns.
- **Course outcomes:** `CO`, `Title`, `Description`, `Bloom` columns.
- **Timetable (HOD only):** Timetable tab > Download Excel sheet. It has the same layout as the printed timetable (Day, Class, one column per period). Type the subjects and teachers; merge cells for labs and lunch; upload it. The picture is made from it and anyone can download it as a PNG. The HOD can also tap a block in the picture to fix its text.

Don't upload real student data to GitHub. `.gitignore` already skips `.xlsx` and `.csv`.

## Calculation (as in the department workbook)
- Internal level: 1 / 2 / 3 when 60 / 70 / 80 % of students score at least 50 %.
- Board level: 1 / 2 / 3 when 55 / 65 / 75 % get D grade or above.
- Overall = 0.3 × internal + 0.7 × board. PO = mapping × overall / 3.
- PO averages use only the course outcomes mapped to that PO.

## AI assistant (later)
Deploy an endpoint that accepts `{"question","role"}` and returns `{"reply"}`, then add the
`ASSISTANT_URL` variable. Keep the AI API key on that server.

## Opening documents
Tap a document, then **Open**. Pictures open inside the app. PDFs, Excel, Word and anything else open in the app installed on the phone for that type (the phone needs one, such as a PDF reader). In a browser they open in a new tab (allow pop-ups).

## Updating an existing Supabase project
If you already ran an older `schema.sql`, run `supabase/update_for_timetable_and_admins.sql` once in the SQL Editor. A fresh project only needs `schema.sql`.

## Adding people
Faculty tab (admin and HOD only) > Add login. The admin enters name, role (Admin, HOD or Teacher), designation, department and a password. An HOD enters only name and password (the role is Teacher). The username is made from the name (for example `arun.kumar`) and shown once with the password so you can pass it on.

## Attainment (CO / PO)
- Only the subject's teacher edits marks, board results, assessments, target and cut-offs; HOD and admin view and export (enforced in the app and by the `write_attainment` policy).
- Teacher flow: download the mark sheet (or result sheet) → fill → upload; marks can also be edited in the app. Export Excel gives the college layout with live formulas; cut-offs live in the TARGET sheet.
- Defaults: a student counts at 50%; internal level 1/2/3 at 60/70/80%; board at 55/65/75%; overall = 0.3X + 0.7Y; target = expert % ÷ 100 × 3. All editable under "Target & settings".
- Existing databases: run the last block of `supabase/update_for_timetable_and_admins.sql`.

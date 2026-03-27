# Supabase Setup

1. Create a Supabase project.
2. Open the SQL Editor in Supabase and run [`supabase-setup.sql`](./supabase-setup.sql).
3. Open [`supabase-config.js`](./supabase-config.js) and replace the empty values with your project's URL and anon key.
4. In Supabase Auth settings, keep email/password sign-in enabled.
5. Open `index.html` in a browser.

Notes:

- The first account that signs up becomes the first `admin`.
- Admins can change roles and delete profiles from the app.
- New users should use the page's `Sign Up` form. Do not place a Supabase service role key in the browser.

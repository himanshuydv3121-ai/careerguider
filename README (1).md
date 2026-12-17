# Disha Ikigai backend (Supabase)
1. Create a Supabase project. Run `schema.sql` once in the SQL Editor.
2. Authentication settings: keep email confirmation on and set your site URL.
3. Put the project URL and publishable key in `backend.js`.
4. Approve a counsellor (SQL Editor, after checking who they are):
   `update public.profiles set verified = true where id = 'USER-UUID';`
5. Run the Security Advisor, and test with two accounts that neither can see the other's data.

## Before real users
- The 18+ tick and parent consent are self-declared. This is NOT verifiable parental
  consent under India's DPDP rules. Get legal advice and add identity verification.
- Publish a privacy notice showing the consent text for version v1.
- Never commit the secret or service_role key.

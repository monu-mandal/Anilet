# Anilet cloud setup

The app is usable locally with no external project. Email and anonymous cloud accounts appear in a configured build. Local profiles remain separate. At first username selection, you can choose to copy a local profile, including diary photos, by verifying its password on the device. This is a one-time copy and requires the old installation data to still be present. Do not uninstall a previous build containing important local progress.

1. In the [Supabase dashboard](https://supabase.com/dashboard), create a Free project under your organization. Pick a nearby region such as Mumbai if available. Store your database password privately.
2. In SQL Editor run [the migration](supabase/migrations/202612220001_animelet.sql) once on the new project. It creates two private tables, a revision check and a private JPEG bucket. Never disable row-level security.
3. In Authentication enable email and anonymous sign-ins. In URL Configuration add the exact redirect URL `dev.lilac.animelet://auth-callback/`. Leave email confirmation enabled. Configure appropriate abuse controls and email delivery before inviting public users.
4. In [Google Auth Platform](https://console.cloud.google.com/auth/clients) configure your branding, contact email and audience. Add your test users if in testing. Create a **Web application** OAuth client for the Supabase browser flow. Copy the callback URL shown by Supabase's Google provider into Google's authorized redirect URIs. It normally looks like `https://PROJECT_REF.supabase.co/auth/v1/callback`. Put the client ID and secret in Supabase's Google provider and enable it. After enabling the provider, set the Actions variable `GOOGLE_ENABLED` to `true` and rebuild to show the Google button. For local builds add `--dart-define=GOOGLE_ENABLED=true`. The Google secret never goes in GitHub or the APK.
5. In [GitHub Actions variables](https://github.com/monu-mandal/Anilet/settings/variables/actions) set `SUPABASE_URL` to the HTTPS project URL and `SUPABASE_PUBLISHABLE_KEY` to the public `sb_publishable_...` key. These values ship in the APK. Never use a privileged key. Run [Build Animelet APK](https://github.com/monu-mandal/Anilet/actions/workflows/build-apk.yml) and confirm the summary says **Cloud-enabled build**.
6. Use the same private signing key across releases as described in README. Builds using temporary test keys can require a reinstall, which removes local profiles and unsigned-in guest data.

## Verification

Sign in with Google and choose a username. Try to register the same name with different capitalization on a second email account. Only one claim should succeed. Add a course, a card and a diary photo, wait until the menu indicates a cloud save, then test restore on another device. Test guest sign-in separately. A guest cannot regain access after signing out or removing the app. Reopening a signed-in installation should restore it without a password prompt.

Cloud accounts include study history, wallet, companion state, diary text and photos. Settings for Android notifications stay local. Cached progress queues for upload after edits. Restores happen at sign-in or relaunch. Avoid editing simultaneously on multiple devices. A revision conflict preserves local changes without overwriting the newer cloud save. Rewards are client-managed, so this is not an authoritative competitive leaderboard.

Local build from a terminal with both public environment variables set

```sh
flutter pub get
flutter test
flutter build apk --release --dart-define="SUPABASE_URL=$SUPABASE_URL" --dart-define="SUPABASE_PUBLISHABLE_KEY=$SUPABASE_PUBLISHABLE_KEY"
```

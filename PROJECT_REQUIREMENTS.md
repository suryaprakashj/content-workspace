# Content Workspace — project requirements

## ⚠️ Always-on rule: responsive UI

**Every screen must be responsive, properly designed and work at all dimensions.**
Check every change against this list before calling it done:

- Small phones (320 dp wide) up to large phones, in portrait and landscape.
- Foldables and tablets: bottom navigation bar under 600 dp, navigation rail from
  600 dp, full sidebar (extended rail) from 1024 dp.
- Content never stretches edge to edge on wide screens: use `ResponsiveBody`
  (max width) and grids with `maxCrossAxisExtent` so columns grow with width.
- No overflow: long text wraps or ends with an ellipsis; rows that can get
  crowded use `Wrap` or `Flexible`.
- Large system font sizes stay readable (no fixed-height boxes around text).
- Safe areas respected (notches, camera cut-outs, gesture bar).
- Both themes (Light and Dark) look right.

## Platform

- Android only for now (Flutter, so iOS can be added later without a rewrite).
- Personal use only; installed as an APK, not through the Play Store.

## Features

### Workspace structure
- Separate **YouTube** and **Instagram** sections, each with many accounts.
- Every account is an independent workspace; data from one account never
  appears in another.

### Each account
- Name, handle, platform.
- Profile picture, logo, banner and cover images.
- Channel description or Instagram bio.
- Branding and content guidelines.
- Account prompts, with defaults.
- Common hashtags and keywords.
- Default publishing information.

### Stories and episodes
- Many story folders per account; each has a main story / full script.
- Many episodes per story, each with script, AI prompts, status
  (Draft, Scripting, Ready, Scheduled, Published) and platform publishing info
  (title, description/caption, tags, schedule, link).
- Files & references at story and episode level; final assets
  (images, thumbnails, videos).

### Shared Resource Library
- Characters, images, backgrounds, documents and reusable (global) prompts.
- Used in stories and episodes by **linking** to the original — no duplicates.

### Navigation
- Dashboard (summary across all accounts, filter by platform and account),
  YouTube, Instagram, Library (incl. Global Prompt Library), Settings.
- Breadcrumbs and an account switcher on every account-level screen.
- Search across accounts, stories, episodes and prompts.

### Security and backup
- All data stored only on the phone. The database is encrypted (SQLCipher) with
  a random key kept in the Android Keystore.
- Optional fingerprint / face / PIN app lock.
- Encrypted backup file export and import (password protected).
- Optional Google sign-in: encrypted backup and restore with Google Drive,
  manual or automatic (daily).

### Theme
- Light and Dark only, chosen in Settings and remembered.

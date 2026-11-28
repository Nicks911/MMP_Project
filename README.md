# KotaKu Lapor

Flutter prototype for the **Warga** experience in the KotaKu Lapor design:

- Browse, search, filter, sort, and map city reports.
- Create a report with a photo, GPS or manually selected map point, category,
  description, urgency, and anonymous-publication option.
- View personal reports, their status, and report discussions; support and flag
  reports, add comments, and submit a demo result appeal.
- Review a demo profile, preferences, points, and badges.

Run with `flutter run`; run widget tests with `flutter test`.

The current app is a local demo: sample reports and interactions live only in
memory and reset when the app restarts. Firebase authentication/Firestore,
Cloudinary uploads, offline persistence and synchronization, Gemini AI,
notifications, and real account statistics are not connected yet. OpenStreetMap
tiles require an internet connection.
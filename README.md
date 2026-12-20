# Renewal Guard: Subscriptions

Track subscriptions and free trials with the date each one charges, the real yearly cost and a reminder before the money leaves. No bank login, no account, Arabic and English.

حارس التجديد: الاشتراكات

## What it is

A renewal calendar you fill in yourself: what you pay, when it renews, and what it costs over a year. Free trials get their own end date so the first charge never arrives as a surprise. Nothing is linked to a bank, nothing is read from your email, and the app never asks for a card. A statement you choose to import is read on this phone and never uploaded.

## Build

```
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

## Store identity

- Package: `com.roidnet.renewalguard`
- Repo: `renewalguard`
- Ads and purchases are wired but inert until their ids exist: an empty id means
  no ad is requested and billing stays unconfigured.

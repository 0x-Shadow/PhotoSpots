# Security Policy

## Supported versions

Security fixes are applied to the latest release only. Older releases are not
maintained.

| Version | Supported |
| --- | --- |
| 1.0.x (latest) | ✅ |
| < 1.0 | ❌ |

## Reporting a vulnerability

Please **do not** open a public issue for a security problem.

Email the maintainer privately (see the repository owner's GitHub profile for a
contact address) with:

- A description of the issue and its impact.
- Steps to reproduce, or a proof of concept.
- The affected version and platform.
- Whether you intend to disclose publicly, and on what timeline.

You will receive an acknowledgement within a few days. Fixes are released as a
patch version and credited to the reporter unless they ask to stay anonymous.

## Scope

In scope:

- Authentication, authorisation, and Row Level Security bypasses in the
  Supabase schema or client.
- Upload abuse (size, MIME, rate-limit bypasses) in `photos` storage.
- Insecure handling of location data or EXIF metadata.
- Vulnerabilities in the published APK or the in-app update channel.

Out of scope:

- Issues that require a rooted/jailbroken device or physical access.
- Social-engineering or spam that the reporting system already handles.
- Denial of service against a self-hosted Supabase project.

## Disclosure

We ask for a reasonable coordination window (typically 30 days) before public
disclosure so a fix can ship. Coordinated disclosure is preferred; we will
not take legal action against researchers who follow this policy in good faith.
EOF
# Security policy

## Reporting a vulnerability

**Please don't report security issues in public issues, discussions or pull requests.**

Report it privately instead:

- **Preferred:** on this repository's **Security** tab, choose **Report a vulnerability**. This
  opens a private advisory that only the maintainers can see. (It needs private vulnerability
  reporting turned on; see `docs/enable-dependabot.md` in the standard this file comes from.)
- **Or email:** __SECURITY_CONTACT__

Please include:

- what is affected and how to reproduce it;
- the impact you expect;
- any suggested fix.

## What to expect

| Step | Target |
|---|---|
| Acknowledgement of your report | within __ACK_DAYS__ business days |
| First assessment (confirmed or not, severity) | within __ASSESS_DAYS__ business days |
| Fix or mitigation for confirmed high/critical issues | as fast as possible; we'll agree a disclosure date with you |

We'll credit you in the advisory unless you ask us not to.

## Supported versions

Security fixes go to the latest release on the default branch. Older versions get fixes only if
stated here: __SUPPORTED_VERSIONS__

## Dependencies

Dependencies are watched by Dependabot (alerts, security updates and daily version updates).
If a vulnerability is in one of our dependencies rather than in our code, a report is still
welcome, especially if we haven't picked it up yet.

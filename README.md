# EB redirect bridge

`index.html` is the page Enable Banking sends the user's browser to after the bank's
consent screen, carrying `?code=…&state=…`. It exists because a universal link does not
hand off to the app across a 302 redirect, so the page forwards the query string into
the app through its `finapp://` custom scheme.

## Why it is moving off github.io

It was hosted at `https://dilyandok.github.io/plaid-bridge/`. The `code` is short-lived
and single-use, so the exposure is small — but it is still an authorization code for a
bank connection, relayed through a US-hosted third party (GitHub Pages, a Microsoft
service), with no DPA and no transfer mechanism covering it. There is no reason to
accept that when the same static page can be served from our own infrastructure inside
the EU.

The new location will be **`https://link.moneybox.bg/eb/`**, served from S3 + CloudFront
in `eu-north-1` (`infra.yaml`).

**That host does not exist yet** — it needs the stack deployed, DNS, and an ACM
certificate in us-east-1. Until then everything still runs from GitHub Pages, and this
directory is laid out to serve both:

| Path | Live now (GitHub Pages) | After cutover (CloudFront) |
|---|---|---|
| `index.html` | `https://dilyandok.github.io/plaid-bridge/` — **the URL registered with Enable Banking**; do not remove it until step 6 below | superseded by `eb/` |
| `eb/index.html` | `…/plaid-bridge/eb/` (identical copy, unused) | `https://link.moneybox.bg/eb/` |
| `privacy/`, `terms/` | `…/plaid-bridge/privacy/`, `…/terms/` — **what the app links to today** | `https://link.moneybox.bg/privacy/` |

`index.html` and `eb/index.html` are byte-identical; keep them that way until the root
copy is deleted at cutover.

## Deploying

`deploy.sh` syncs this directory to the bucket and invalidates the CloudFront
distribution. It needs two values, which are outputs of the CloudFormation stack that
creates them (`infra.yaml`):

```bash
export BRIDGE_BUCKET=moneybox-eb-bridge
export BRIDGE_DISTRIBUTION_ID=EXXXXXXXXXXXXX
AWS_PROFILE=moneybox ./deploy.sh
```

## Cutover checklist

Both sides must change, and the order matters — the redirect URL in the session request
has to match the one registered with Enable Banking exactly, or the flow fails at the
last step, *after* the user has already authenticated with their bank.

1. Create the bucket and distribution (`infra.yaml`), point `link.moneybox.bg` at the
   distribution, and issue an ACM certificate in **us-east-1** (CloudFront requires that
   region for custom-domain certificates, regardless of where the bucket lives).
2. Deploy this page and confirm `https://link.moneybox.bg/eb/` loads.
3. Add the new URL to the **allowed redirect URLs** of both Enable Banking applications
   (sandbox and production) — *alongside* the old one, not replacing it.
4. Deploy the backend. `eb-create-session` reads `EB_REDIRECT_URL`, which defaults to
   the new URL; it can be pinned back to the old one by setting the variable, which is
   the rollback.
5. Run one real consent flow end to end on each environment.
6. Only then remove the github.io URL from the Enable Banking applications, and delete
   the `plaid-bridge` GitHub Pages repository.

## Note on the page itself

It deliberately does nothing but forward. No analytics, no fonts, no external requests
of any kind — the query string it handles contains an authorization code, and every
third-party asset on the page would be another party seeing the `Referer`.

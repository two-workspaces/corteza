# Deploy and Host Corteza on Railway

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/corteza?referralCode=sLjDXb&utm_medium=integration&utm_source=button&utm_campaign=corteza)

[Corteza](https://github.com/cortezaproject/corteza) is an open-source low-code platform for building CRM, case management and other record-based business apps. You define modules and fields, lay out pages and charts, automate the steps between them with visual workflows, and decide who may see or change each record. This template runs Corteza 2026.9.1 from the pinned official image with its own Postgres database, and the owner's account is ready to use.

## About Hosting Corteza

- **Closed to strangers from the start.** On a new Corteza sign-up is open and the first account becomes the super administrator. Here sign-up is closed and the owner exists before the site opens.
- **Two services, wired together.** Corteza with all its web apps, and Postgres on the private network.
- **Files are kept.** Attachments are stored on a volume, records in Postgres, so both survive redeploys.
- **A clear page instead of a crash loop.** If a variable is wrong or Postgres can't be reached, the site says what to fix and leaves your data alone.

## Common Use Cases

- A CRM shaped to your own sales process, with leads, accounts and quotes
- Case management, inventory, applications and approvals
- Replacing shared spreadsheets with forms, permissions and an audit trail

## Dependencies for Corteza Hosting

- PostgreSQL 17, included

### Deployment Dependencies

- [Corteza source on GitHub](https://github.com/cortezaproject/corteza)
- [Corteza documentation](https://docs.cortezaproject.org)
- [Template source on GitHub](https://github.com/two-workspaces/corteza)

### Implementation Details

**Sign in.** Set `ADMIN_EMAIL` to your address when you deploy. When the first deploy has finished, open the Corteza service's domain and sign in with that address and `ADMIN_PASSWORD` from the service's **Variables** tab. Those two are only used on the first boot; change the password later in your profile.

**Build an app.** Open **Low Code**, create a namespace, add a module with its fields, then a page to show and edit its records. The **Workflow Designer** automates what happens when a record changes, and **Admin Area** holds users, roles and settings. Corteza starts empty: ready-made apps such as a CRM aren't part of the image, but a namespace exported from another Corteza can be imported.

**Add people.** Create users and give them roles in **Admin Area**. A new user has no rights until a role grants them. To let people register themselves, turn on sign-up in **Admin Area**, under **Settings**.

**Email.** Fill in the `SMTP_*` variables before the first deploy for invitations and password resets. Corteza copies them into its settings once; after that, change them in **Admin Area**. If you add SMTP later, turn on password reset there too. Railway allows outbound SMTP on the Pro plan only. Without email, an administrator sets a forgotten password.

**Custom domain.** Add it to the Corteza service in Railway, set `DOMAIN` to it without `https://`, and redeploy.

**Workflows and private addresses.** `HTTP_CLIENT_RESTRICTED_NETWORKS=private` stops workflows and integrations from calling services on your private network. Set it to `link-local` if they need to.

**Memory and cost.** In our tests Corteza used 80 to 150 MB and Postgres about 100 MB, roughly $2 to $3 a month at Railway's price of $10 per GB, plus a little CPU and storage. Both fit plans with 0.5 GB per service.

**Backups.** Records, apps and users are in Postgres, attachments on the Corteza volume. Turn on Railway's volume backups for both.

Notes and limits:

- Automation scripts written in JavaScript need Corteza's separate Corredor server, which this template leaves out. Workflows don't need it. If you run one, set `CORREDOR_ENABLED=true` and `CORREDOR_ADDR`.
- PDF templates need a Gotenberg service, also not included.
- This template is independent of the Corteza project and Planet Crust. Corteza is licensed under Apache-2.0, and this template's wrapper files under MIT.

## Why Deploy Corteza on Railway?

Railway is a singular platform to deploy your infrastructure stack. Railway will host your infrastructure so you don't have to deal with configuration, while allowing you to vertically and horizontally scale it.

By deploying Corteza on Railway, you are one step closer to supporting a complete full-stack application with minimal burden. Host your servers, databases, AI agents, and more on Railway.

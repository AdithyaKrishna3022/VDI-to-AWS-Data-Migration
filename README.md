# VDI to AWS: data and desktop migration

Moving a Windows VDI estate to AWS end-user computing: **WorkSpaces Applications (AppStream 2.0)** for kiosk and
shared app streaming, **WorkSpaces Personal** for named desktops, all built from code and automated end to end.

Freelance engagement. Client details, people and resource names are anonymised; bucket and account values are placeholders.

## Architecture

![VDI to AWS architecture](docs/architecture.png)

Editable source: [`docs/architecture.drawio`](docs/architecture.drawio) (open at [app.diagrams.net](https://app.diagrams.net), File > Open from > Device).

| Layer | AWS services | What was delivered |
|---|---|---|
| Golden and kiosk images | WorkSpaces Applications image builder, S3, IAM | Silent PowerShell installs pulled from S3, verified through the Uninstall registry, then captured with Image Assistant. The kiosk image locks the builder down to exam apps |
| Streaming | WorkSpaces Applications fleet and stack, SAML (Okta) | Domain-joined fleet; users sign in through SAML and see app tiles, not a full desktop |
| Shared-session hygiene | Group Policy, Task Scheduler, PowerShell | Session cleanup wipes each user's profile data on logoff, so the next user on a shared host starts clean |
| Desktop lifecycle | EventBridge, Lambda, Directory Service (LDAPS), DynamoDB, Secrets Manager, SSM, CloudWatch, SNS | AD group membership drives desktops: join the group to get one, leave or get disabled to lose it after a grace period. Circuit breakers stop mass removals |
| Delivery | Terraform, GitHub Actions (OIDC), EC2 Image Builder | Plan, approve, then apply exactly the reviewed plan; image pipelines produce WorkSpaces bundles |

## What's in this repo

| Folder | Contents |
|---|---|
| [`Golden-Image-Creation/`](Golden-Image-Creation/) | `install-golden.ps1` (fetch, silent install, verify, clean up), S3 and installer-lock diagnostics, a Zoom install check, the one-line bootstrap command, and the build guides (`.docx`) |
| [`KioskPool-Image-Creation/`](KioskPool-Image-Creation/) | `Install-ExamBrowser.ps1`: installs an exam client that bundles Safe Exam Browser, working around an installer that launches a non-silent sub-setup |
| [`Session-Cleanup/`](Session-Cleanup/) | `Cleanup-Session (1).ps1`: per-user cleanup for shared Windows Server hosts, run by Group Policy and a SYSTEM scheduled task |
| [`docs/`](docs/) | Architecture diagram |
| `Golden Image and Kiosk Build Newcomer Overview.docx` | Onboarding guide: the console flow, the Terraform flow, and the walls hit along the way |

The Terraform modules and Lambda code for the desktop lifecycle are described above but not published here.

## Design choices worth knowing

- **Images are rebuilt, not patched.** Installers live in one S3 prefix; one command on the builder runs the install script, which removes the installers, its logs and itself before the image is captured.
- **No credentials on the image.** The builder reads S3 through an attached IAM role (instance profile). Never run `aws configure` on a builder: the keys would be baked into the image.
- **Fail closed.** The lifecycle sync aborts on any partial AD read, so a missing group can never deprovision its users.
- **Removals are rate-limited.** A circuit breaker withholds deprovisions above a count or percentage of the fleet and raises an alert; creates still proceed.
- **Reviewed plans only.** CI applies the saved plan whose SHA-256 matches the approved one.

## Using the scripts

Set the placeholders first: `<installers-bucket>` in `Golden-Image-Creation/install-golden.ps1`, `diag-s3.ps1` and the
install command, and the installer path parameters of `Install-ExamBrowser.ps1`. Run them in an elevated PowerShell on
the image builder.

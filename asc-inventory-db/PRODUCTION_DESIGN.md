# Production deployment and data-protection design

## Scope and current hosting decision

This document is a target design, not a security certification, HIPAA
attestation, or claim that the current repository is production-ready.

The current IONOS shared-hosting plan is restricted to synthetic/demo data.
Do not place real patient-linked schedules, case records, patient tokens,
clinical usage, or other PHI on that plan. Removing a name or MRN does not by
itself de-identify a schedule or case record. Keep the source-system linkage
key outside this application; treat pseudonymous case data as PHI unless the
covered entity has established that it meets an approved de-identification
method.

The [IONOS shared web-hosting product page](https://www.ionos.com/hosting/web-hosting)
does not establish that a particular account, database, or add-on is covered
by a Business Associate Agreement (BAA). Before handling real operational
healthcare data, obtain written confirmation of the exact eligible services,
execute the necessary agreements, and verify the technical and contractual
controls with qualified privacy and security reviewers. If those conditions
cannot be met, keep the application synthetic-only.

## Target production topology

For a future PHI-capable deployment, use separately controlled infrastructure
whose exact services are covered by the required agreements:

1. **Users and edge:** browsers connect over TLS to a maintained edge/WAF and
   rate-limited web/API service. Do not expose MariaDB to the public internet.
2. **Application:** place the API and background workers in a private network.
   Enforce tenant, facility, role, and resource authorization on every request.
   Use separate, least-privilege identities for the API, workers, migrations,
   reporting, and backups.
3. **Identity:** delegate sign-in and MFA to an established OIDC/SAML
   implementation. Do not implement an identity protocol or store passwords,
   MFA secrets, or bearer/refresh tokens in this database. A self-hosted,
   maintained identity product can be operated by the project team, but it
   still needs secure configuration, patching, key rotation, monitoring, and
   independent review. Map users by the pair `(issuer, subject)`, not by a
   globally unique subject alone.
4. **Database:** run supported MariaDB/InnoDB on private, encrypted storage.
   Require TLS for all database connections, disable public ingress, restrict
   network access to application components, and store secrets in a managed
   secret store rather than source control or application images.
5. **Audit and monitoring:** send security/access events to a separately
   protected, monitored, tamper-resistant logging service. The application
   database audit tables are useful metadata, not immutable evidence against
   a database administrator.
6. **AI and integrations:** use allowlisted, narrowly scoped application tools.
   Do not send PHI to an LLM or other processor until the organization approves
   the specific service, configuration, data flow, and required agreements.
   Prevent model output from directly confirming bookings, changing clinical
   records, or executing purchasing actions.

## Database and application controls required before PHI

The current SQL is a foundation, not a complete enforcement boundary. Close
these gaps in the application and schema before production PHI:

- **Tenant isolation:** MariaDB does not provide row-level security in this
  design. Every API query must be scoped using the authenticated organization
  and facility, not a caller-supplied tenant ID. The current foreign keys do
  not universally prove that every referenced row belongs to the same
  organization/facility. Before multi-tenant PHI, either use a separate
  database boundary per customer or add tenant-consistent composite keys and
  foreign keys throughout, then test cross-tenant access denial.
- **Identity mapping:** `users.external_subject` in the initial schema is
  globally unique without an issuer. Retire it as the production identity key;
  use `user_identities(issuer_url, subject_id)` as the canonical mapping and
  migrate demo lookups accordingly. Validate issuer, audience, signature,
  expiry, nonce/state, and approved claims in the application; review account
  linking and deprovisioning to prevent account takeover.
- **Authorization:** the permission catalog and role mappings are not
  self-enforcing. Check active membership, facility scope, and permission for
  reads, writes, exports, background jobs, and chat tools. Deny by default;
  test privilege escalation and tenant-boundary cases.
- **Scheduling concurrency:** reservation tables do not prevent overlapping
  intervals by themselves. In one transaction, lock the relevant room/staff
  resources, re-check operating hours, credentials, availability, and active
  reservations, then persist the case and all reservations atomically.
  Concurrent booking tests must prove that conflicts cannot both succeed.
- **Inventory and costing integrity:** record inventory changes as ledger
  entries and update lot balances atomically. Restrict correction to audited
  reversal/adjustment workflows. Finalized cost snapshots must not be silently
  rewritten; use a new versioned run for corrections.
- **Minimum necessary and logging:** do not add names, MRNs, dates of birth,
  free-text clinical notes, or source-system linkage secrets to schedule,
  assistant, recommendation, or audit records. Redact logs and exception
  telemetry. Enforce retention and deletion in tested jobs, including backup
  expiry and legal holds.
- **AI governance:** record the model/service and policy version, permitted
  input scope, recommendation, and human reviewer. Require human approval for
  staffing and operational decisions. Cost ranking is subordinate to
  credential, availability, clinical, and facility eligibility rules; it is
  not a clinical quality or patient-outcome determination.

## Encryption, backups, and recovery objectives

The requested targets are **RPO no greater than one hour** and **RTO no
greater than four hours**. They are operational objectives that must be
measured in the selected hosting product, not guarantees supplied by this SQL
repository.

- Encrypt database storage, backups, replicas, and exported files. Keep
  encryption keys separate from the data and restrict/monitor key access.
- Take encrypted full backups and continuously or frequently ship MariaDB
  binary logs to a separate protected backup location. Configure the log
  shipping interval and alerting so a tested restore point is less than one
  hour old; target 15 minutes or less to leave recovery margin.
- Keep backup credentials separate from application/database credentials.
  Protect backups from routine application deletion and define retention,
  expiry, legal-hold, and secure disposal policies.
- Maintain a documented restore runbook for the database, application
  configuration, secrets/keys, and required dependencies. A replica alone is
  not a backup and may replicate accidental deletion or corruption.
- Run scheduled restore drills in an isolated environment. Measure time to
  restore service against the four-hour objective and verify data consistency
  against the one-hour objective. Record results, remediation, and owners.
  Do not declare the objectives met until drills meet them.

## Database release and operations

- Keep `docker-compose.yml` as a local synthetic-data development bootstrap,
  not a production deployment. Do not expose its database port or use its
  initialization scripts as an upgrade mechanism.
- Use a migration tool or controlled, versioned migration runner for deployed
  databases. Track applied versions, review destructive changes, take a
  verified backup before risky changes, and use expand/migrate/contract
  releases where rollback is required.
- Separate schema migration privileges from runtime privileges. The runtime
  application account must not create/drop tables or alter audit/security
  configuration. Limit direct operator access and audit it.
- Monitor database capacity, connection saturation, replication/binlog lag,
  backup completion, failed logins, authorization denials, and restore status.
  Maintain patching, vulnerability management, incident response, and
  documented change/access reviews.

## Production launch gates

Do not load real clinic data until all applicable gates have evidence and an
accountable owner:

1. Hosting product and every data processor reviewed; required agreements
   executed and eligible services confirmed in writing.
2. Privacy/security risk analysis, minimum-necessary data map, retention
   policy, incident process, and workforce procedures approved.
3. Authentication, MFA, account lifecycle, authorization, tenant isolation,
   and audit delivery implemented and security-tested.
4. TLS, encryption/key management, private networking, secrets handling,
   patching, monitoring, and protected backups configured and reviewed.
5. Scheduler race/conflict tests, inventory/cost reconciliation tests, and
   application-level audit tests pass.
6. Recovery drills demonstrate RPO <= 1 hour and RTO <= 4 hours.
7. LLM/model data handling is approved for the exact provider and configuration;
   otherwise real patient-linked context is excluded from model calls.
8. Independent security testing and qualified privacy/legal review are
   complete, with findings addressed.

Until these gates are complete, use only the deterministic fictitious dataset
in this repository. Schema presence alone does not make an application
production-ready or HIPAA-compliant.

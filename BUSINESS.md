# Simul8 - Business Requirements & Functionality

> Audience: product owners, business analysts, and anyone evaluating what
> Simul8 **does for the business**. For architecture read `README.md`; for
> wire-level detail read `DESIGN.md`.

## 1. Business Purpose

- **Make the outside world driveable.** Every external platform the platform
  and its verticals depend on - mobile networks, card networks, payment
  schemes, identity verifiers, certificate authorities - can be driven without
  the real party.
- **Demonstrate the full flow.** A demo, a training session, or a customer
  proof can exercise a card authorization, an SMS OTP, a payment settlement,
  or an identity check end to end.
- **Test without secrets or live accounts.** No production credential, no
  live network, no account limit.
- **One place to look.** Operators see every simulator, its state, its
  scenario, and its message log in one console.

## 2. Business Scope (What the Service Provides)

| Capability | What it does |
|---|---|
| Mobile network simulation | A GSM modem answering the AT command set, an SMSC delivering status reports and inbound SMS, and the SMS aggregator endpoints |
| Mail and webhook simulation | An SMTP relay gateway and a signed webhook receiver |
| Push simulation | APNs and FCM device delivery endpoints |
| PKI simulation | An RFC 8555 certificate authority and a DNS provider API for certificate validation |
| Identity-provider simulation | An enterprise OIDC/SAML identity provider with group and role claims |
| Card simulation | ISO 8583 and ISO 20022 card authorization flows, the debit rail, the wallet token service, and scheme service endpoints |
| Payment simulation | Outbound payment scheme acknowledgements and returns, and the bank rails |
| Data simulation | The mobile-document identity verification, a sanctions watchlist feed, and a securities position and price feed |
| Scenario control | A named, deterministic script per simulator that an operator activates |
| Simulated clock | Advance time for an environment so deferred events fire without waiting |
| Seeded world | Synthetic phone numbers, devices, cards, accounts, identities, watchlists, positions per environment |
| Message log and replay | Every simulated interaction recorded, readable, and replayable |
| Operator console | A management UI: simulator status, scenario picker, seeded-world editor, live log, clock, reset, audit view |

### What the extension does NOT own (business boundary)

| Concern | Owner |
|---|---|
| User identity, sessions, machine credentials | Sentin8:Auth |
| Authorization policy decisions | Shield |
| A tenant's business records (cards, accounts, tickets) | The owning vertical service |
| Secret custody | Sentin8:Secrets |
| The real outside party's business logic | The outside party |
| Live customer traffic | Nobody - a simulator is a sandbox |

## 3. Business Capabilities

| Area | Business rule |
|---|---|
| Determinism | The same scenario inputs always produce the same response; a test can rely on the bytes |
| Enablement | A simulator answers only where an operator enabled it; a disabled simulator refuses rather than pretending |
| Marking | Every simulated response is marked simulated; no consumer can mistake it for live |
| Isolation | A tenant's scenarios, seeds, and runs are its own; no cross-environment visibility |
| Audit | Every simulated interaction and every operator mutation is journaled |
| No fabrication | A simulator never invents an identity, a certificate, or a token it has no seed for |
| No direct call | A consuming service never calls Simul8: the simulator stands in at the outside party's address and protocol |
| Explicit opt-in | An environment adopts a simulator by configuring it like a real provider; nothing defaults to a simulator |

## 4. Business Events

| Event | When it fires |
|---|---|
| `simul8:control:scenario:activated` | An operator activates a scenario for an environment |
| `simul8:control:clock:advanced` | Simulated time is moved forward |
| `simul8:control:environment:reset` | An environment is reset to its seeded state |
| `simul8:mobile:message:submitted` / `:delivered` / `:received` | An SMS is accepted, a status report arrives, an inbound SMS arrives |
| `simul8:cards:authorisation:simulated` / `:declined` | A card authorization is played |
| `simul8:payments:scheme:acknowledged` | A scheme answers an outbound transfer |

## 5. Business Rules & Invariants

1. A scenario is deterministic.
2. A simulator answers only where it is enabled.
3. Every simulated response is marked simulated and recorded.
4. A simulator holds no production credential and never mints a real identity,
   token, or certificate.
5. A tenant's data is isolated to its environment.
6. A simulator never writes another service's domain tables.

## 6. Target-User Roles & Use Cases

| Persona | What they do with Simul8 |
|---|---|
| Developer | Points a service at a simulator instead of the outside party; writes a test against a deterministic scenario |
| QA / test engineer | Runs a journey through the platform and its verticals without live accounts |
| Operator | Enables a simulator in an environment, picks a scenario, seeds the world, watches the log |
| Sales / solutions engineer | Runs a live demonstration of a full business flow |

## 7. KPIs / Success Criteria

| KPI | Target |
|---|---|
| Determinism | The same inputs always produce the same bytes across runs and hosts |
| Time to drive an outside party | A simulator is enabled and answering in a few minutes, with no live account or credential |
| Test reliability | No flaky outcomes from a simulated outside party |
| Observability | Every interaction is visible and replayable |

## 8. Dependencies & Reliance on Other Services

| Dependency | For what |
|---|---|
| Sentin8:Auth | Machine credentials, token verification |
| Shield | Every authorization decision |
| Sentin8:Bus | Scenario and clock state to the family services, domain events |
| Sentin8:Sys | Audit journal ingest |
| Sentin8:Secrets | Credential references |
| Sentin8:Dash | Hosting the SDUI admin pages |

## 9. Acceptance Criteria

1. Every in-scope simulator in the catalogue is an enrolled service speaking
   the real party's wire protocol.
2. An operator can enable a simulator, activate a scenario, seed the world,
   advance the clock, read the log, and reset an environment through the
   console.
3. The platform and the bank run their journeys against Simul8 with their
   in-service sandbox simulators removed.
4. Every action is authorized by Shield and recorded in the audit journal.
5. A disabled simulator refuses rather than pretending.

## 10. Open Business Questions

- Whether a vendor-facing billing or usage report is needed for simulator use
  by external partners.
- Whether scenarios should be shareable across environments as a library.

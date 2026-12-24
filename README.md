# simul8 - the Sentin8 external platform simulators extension

**Website: [simul.sentin8.dev](https://simul.sentin8.dev/)** - the product pages, the per-service design of record, and the security model.

> Audience: anyone evaluating or onboarding to simul8. This file is the
> overview (what the extension is, why it exists, how it fits the platform).
> For wire-level and table-level detail read `DESIGN.md`; for the business
> functionality and the requirement traceability read `BUSINESS.md`.

## 1. Summary

simul8 is the Sentin8 **Extension** that provides the external platforms the
platform and its verticals depend on: mobile networks and GSM modems for SMS,
the card networks a bank issues cards against, payment schemes and bank rails,
identity verifiers and providers, certificate authorities, watchlists, and
collateral feeds.

Each outside party is an enrolled service speaking that party's own wire
protocol, driven by a deterministic scenario script, and operability is a
first-class requirement: an operator selects a scene, seeds the synthetic
world, advances a simulated clock, reads the message log, and resets the
environment through one console.

**The external-party rule.** Simul8 is the outside world, not a dependency
of the platform. No platform or vertical service imports Simul8, calls its
management API, or adds a compile-time dependency on it. A consuming
service keeps its existing outside-party adapter unchanged: in a sandbox
environment the outside party's address resolves to the simulator, and the
simulator answers the party's protocol. Where the outside party initiates
(a card network calling the issuer, a webhook subscriber, a regulator
portal), the simulator is the client.

**Each environment opts in.** An environment adopts a simulator by adding the
same provider configuration it would add for the real outside party - a post
gateway row, a modem row, a push provider row, an ACME upstream directory, an
enterprise connection, a payments integration. Nothing defaults to a simulator:
an environment with no such configuration reaches the real party or fails
exactly as today.

The extension is a tenant of the platform - it uses Sentin8:Auth for identity,
Shield for authorization, row-level security for isolation, the outbox and the
audit journal for its own records, and Sentin8:Dash for its administration.

## 2. Motivation

Every service in the tree has an outside edge. Today those edges are exercised
in three disconnected ways: simulators that ship inside the services they
simulate behind a per-service sandbox switch, fakes that live only in test
harnesses, and outside parties with no simulator at all.

- **A simulator inside the service it exercises is a test branch in
  production code.** It duplicates the sandbox gate, the scope, the exposure
  guard, and the audit surface in every consumer.
- **A fake in a test harness is unreachable.** An operator, a demo, or another
  service cannot use it.
- **An outside party with no simulator cannot be driven.** The code that
  integrates with it runs for the first time against the real party.

## 3. Documentation map

| Document | Scope |
|---|---|
| `README.md` | This file - extension overview, architecture, trade-offs |
| `DESIGN.md` | Extension Detailed Design Document: service boundaries, the control plane, the data model, the API surface, failure and recovery |
| `BUSINESS.md` | Business Requirements Document: every capability, the business rules, the BR-SIM-* traceability matrix |
| `registry.md` | The registration contract: what is declared where and applied by which CLI verb |
| `{service}/DESIGN.md` | Per-service Detailed Design Document (tables, endpoints, invariants) |
| `{service}/BUSINESS.md` | Per-service business functionality |
| `{service}/README.md` | Per-service overview |
| `{service}/PRODUCT.md` | The product guide the public website harvests |
| `simul8-site/` | The public website (`simul.sentin8.dev`), built on the shared site engine |

The public website is `simul.sentin8.dev`, built from this repository's
services by `simul8/simul8-site`. The programme design of record is the
tree-root `design/sentin8-simul8-simulators-design.md`.

## 4. Architecture

```mermaid
graph TD
    subgraph EXT["simul8 - the outside world (separate, independent)"]
        CTRL["simul8:control<br/>scenarios, clock, seeds, run log"]
        MOBILE["simul8:mobile<br/>GSM modem, SMSC, SMS aggregators"]
        MAIL["simul8:mail<br/>SMTP relay, webhook receiver"]
        PUSHS["simul8:push<br/>APNs, FCM"]
        PKI["simul8:pki<br/>ACME CA, DNS provider"]
        IDP["simul8:identity<br/>OIDC/SAML provider"]
        CARDS["simul8:cards<br/>ISO 8583, ISO 20022, debit rail, token service"]
        PAYS["simul8:payments<br/>schemes and bank rails"]
        DATA["simul8:data<br/>identity verification, watchlist, collateral feed"]
        CONSOLE["simul8-console<br/>Flutter operator app"]
    end

    SMS["sentin8:sms"] -- "AT commands to the modem address" --> MOBILE
    POST["sentin8:post"] -- "SMS provider API / relay gateway_url" --> MOBILE & MAIL
    PUSH["sentin8:push"] -- "APNs / FCM HTTPS" --> PUSHS
    ACME["sentin8:acme"] -- "upstream ACME directory + DNS API" --> PKI
    AUTH["sentin8:auth"] -- "OIDC / SAML federation, signed webhooks" --> IDP & MAIL
    PAY["bank8:payments"] -- "ISO 8583 / 20022 auth at the switch, schemes" --> CARDS & PAYS
    CMP["bank8:compliance"] -- "mdoc presentation, watchlist pull" --> DATA

    CONSOLE -- "BFF proxy (operator only)" --> CTRL
    CTRL -- "MemBus scenario / clock state" --> MOBILE & MAIL & PUSHS & PKI & IDP & CARDS & PAYS & DATA
```

## 5. Key traits and data structures

- **The deterministic scenario.** Every simulator plays a named, pure script:
  no wall clock, no randomness, the same inputs produce the same bytes. This
  is the contract the bank's existing sandbox scripts follow, lifted out of
  the services they served.
- **The control plane (`simul8:control`).** A simulator registry, a scenario
  registry, per-environment enable state, a simulated clock, the seeded
  world, and the run log. State reaches the simulator services over MemBus, so
  the control plane is never on a protocol request path.
- **The safety interlock.** A simulator answers only where it is enabled for
  the environment; every response is marked simulated; no simulator holds a
  production credential; every interaction is recorded and journaled.

## 6. Rationale, trade-offs, and alternatives

- **Why an extension, not a platform service**: an outside party is not owned
  by one vertical, and the extension pattern (own database, own facade SDK,
  enrolled, zero compile-time platform knowledge) already exists twice.
- **Why one service per family, not one per simulator**: a family shares a
  protocol and a seed set, and a process per simulator would multiply the
  fleet without buying isolation.
- **Why the control plane is separate from the protocol services**: the
  protocol services must be able to answer when the control plane is
  unreachable; they cache the last-known scenario and record locally.
- **Rejected: keeping the sandbox simulators inside the consuming services**.
  That duplicates the sandbox gate in every consumer and makes the simulator a
  production code path.

## 7. Licensing

Apache-2.0. See `LICENSE`.

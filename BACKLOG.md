# simul8 - Extension Delivery Backlog

Stories for the simul8 extension, grouped by family. Every story lands at
its final target state: no story is a phase, a wave, or a temporary
fallback, and no story ships a path that a later story replaces.

The platform's single story backlog remains `../backlog.md`; the aggregate
SIMUL8 row there points at this file for the per-family breakdown.
Platform-owned prerequisites are referenced by their platform ID and are
never implemented in this extension.

Design of record: `../design/sentin8-simul8-simulators-design.md`.
Extension design: `DESIGN.md`, `BUSINESS.md`, `registry.md`.

## Conventions

- **Priority**: `P0` blocks the first usable extension · `P1` required for
  the stated capability set · `P2` planned · `P3` opportunistic.
- **Estimate**: `S` up to 1 day · `M` up to 3 days · `L` more than 3 days.
- **Status**: every row starts `Open`. A story is marked `Done` in the same
  change that implements it, and the design section it references is updated
  in that same change.
- **Design reference**: every story names the section of a `DESIGN.md` or
  `BUSINESS.md` that specifies it. Code comments reference the design section,
  never a story ID.
- **No migration stories.** This is a greenfield extension: schemas are
  written at their target shape, and a schema change is a change to the
  `CREATE TABLE` plus the data structures.

## The governing rule (design §1.3)

**Simul8 is the outside world.** A simulator stands in at the outside
party's own address and speaks that party's protocol. No platform or vertical
service imports Simul8, calls its management API, or holds a compile-time
dependency on it.

**Each environment opts in by configuring the simulator the same way it
would configure the real provider** (design §4.5):

- an **sms** gateway row (`post.gateways`, provider kind) pointing at the
  simulator's endpoint, or a modem row whose `tcp_addr` is the simulator;
- a **push** provider row (`push.providers`) whose `config.host` names the
  simulator's APNs/FCM endpoint;
- an **acme** upstream directory URL pointing at the simulator's ACME
  directory;
- an **auth** enterprise connection whose `discovery_url` is the simulator's
  OIDC issuer;
- a **payments** integration / core version whose `base_url` is the
  simulator's scheme endpoint;
- a **compliance** watchlist source or **lending** collateral feed whose
  endpoint is the simulator.

An environment that adds no such configuration uses the real outside party
or fails exactly as it does today. A simulator answers **only** where an
operator enabled it for that environment.

## Story dependency order

Dependencies below are build order, not rollout stages. The SDK and control
plane must exist before any family service compiles; a family service must
exist before its counterparty's opt-in can be exercised.

1. SDK (`SIMUL8-2`) → control plane (`SIMUL8-3`)
2. Per-environment opt-in surface (`SIMUL8-16`) → every family story
3. Family services (`SIMUL8-4` .. `SIMUL8-11`)
4. Operator console (`SIMUL8-12`) and migration (`SIMUL8-13`)
5. The market, clearing and open-finance families (`SIMUL8-17`, `SIMUL8-18`,
   `SIMUL8-19`)
6. Verification (`SIMUL8-14`); the open catalogue (`SIMUL8-15`)

## Stories

| ID | Priority | Estimate | Description | Status |
|---|---|---|---|---|
| SIMUL8-0 | P1 | S | **Record the design of record and the complete simulator inventory.** `design/sentin8-simul8-simulators-design.md`: the problem (simulators live inside the services they simulate, or in test harnesses, or nowhere), the external-party rule, the per-environment opt-in rule, the service boundaries, the control plane (scenario, simulated clock, seeded world, safety interlock), the data model, the API surface, the invariants, and the full simulator catalogue with the landing scope marked. | Done |
| SIMUL8-1 | P1 | M | **Scaffold the `simul8` extension group.** Group root (`README.md`, `DESIGN.md`, `BUSINESS.md`, `VERSION`, `catalog.json`, `vertical-registry.json` `kind: extension`, `registry.md`, `Makefile`, `BACKLOG.md`, `.gitignore`, `AGENTS.md` with the digest embedded verbatim, `scripts/check-agents-md.sh simul8` clean), GitHub org `Simul8-dev`, and the root index + governance guard wiring. | Done |
| SIMUL8-2 | P1 | M | **Build and publish the `simul8-sdk` facade repository.** The namespace facade (`simul8::contracts`, `simul8::admin_ui`, `simul8::runtime`): the simulator/scenario/run/clock/seed vocabulary, the deterministic-scenario check, the SDUI page builders, and the shared simulator service skeleton (state, certificate-first auth, tenant-context transaction, scenario cache, run recorder, safety interlock, management endpoints). Contracts/admin stay dependency-light; only the runtime links the platform SDK. Published `Simul8-dev/simul8-sdk` tag `simul8-v1.0.1` (facade, contracts, admin-ui, runtime with the per-env opt-in cache). | Done |
| SIMUL8-3 | P1 | L | **`simul8:control` - the control plane.** Schema `control` (8 tables, all `FORCE RLS`): simulator registry, scenario registry, `env_provider_configs` (the per-env opt-in), scenario activation, the simulated clock, the seeded-world store, the run log, and the reset operation. Management API plus scenario/clock/opt-in state over MemBus. Built (warning-free, tests green, schema verified against a live database) and published `Simul8-dev/simul8-control` tag `simul8-control-v1.0.0`. | Done |
| SIMUL8-4 | P1 | L | **`simul8:mobile` - GSM modem, SMSC, SMS aggregators.** The AT-command bridge over a TCP listener (the exact command set `sentin8:sms` drives in PDU mode: `ATE0`, `ATQ`, `AT+CMEE=1`, `AT+CMGF=0`, `AT+CSCS`, `AT+CPIN?`, `AT+CNMI`, `AT+CPMS`, `AT+CSQ`, `AT+CREG?`, `AT+CNUM`, `AT+CMGS` with `>` prompt and Ctrl-Z, `AT+CMGR`, `AT+CMGL=4`, `AT+CMGD`), a deterministic `Modem` state machine and SIM `SmsStore`, GSM7/UCS-2 SMS-DELIVER and SMS-STATUS-REPORT PDU encoders, `+CMTI`/`+CDSI` URCs, and the SMS aggregator HTTP endpoints (Twilio `Messages.json`, AWS SNS `Publish`, VoIP.ms `rest.php`) at the providers' own paths. Built (warning-free, 8 tests green, schema verified against a live database, bare-CR AT framing corrected after a test hang) and published `Simul8-dev/simul8-mobile` tag `simul8-mobile-v1.0.0`. | Done |
| SIMUL8-5 | P1 | M | **`simul8:mail` - HTTP SMTP relay and webhook receiver.** The `post` `smtp_relay` gateway contract (JSON POST, bearer auth, retryable/permanent failures), and a signed webhook receiver (HMAC + timestamp verification, 2xx/4xx/429/timeout responses) for `sentin8:auth` and `bill8:webhooks`. | Done |
| SIMUL8-6 | P1 | M | **`simul8:push` - APNs and FCM endpoints.** APNs HTTP/2 `/3/device` (device token, topic, JWT bearer, 410/429/503 responses) and FCM HTTP v1 `messages:send` (project id, OAuth bearer, UNREGISTERED) at the providers' own paths. Enables `sentin8:push` provider rows that name the simulator as the provider endpoint. | Done |
| SIMUL8-7 | P1 | L | **`simul8:pki` - upstream ACME CA and DNS provider.** An RFC 8555 directory (new-nonce, new-account, new-order, authz, http-01 and dns-01 challenges, finalize, certificate) that `sentin8:acme`'s upstream relay drives, plus a Cloudflare-compatible zone/record API for the `_acme-challenge` TXT record. Replaces the ACME service's integration-test mock directory. | Done |
| SIMUL8-8 | P1 | L | **`simul8:identity` - the enterprise identity provider.** OIDC discovery, authorize, token, JWKS and userinfo, and SAML metadata/ACS, with group and role claims, MFA factors, and configurable failure scenes. Drives `sentin8:auth`'s enterprise-connection flows (OIDC, SAML, social OAuth subset) when an environment's connection points at it. | Done |
| SIMUL8-9 | P1 | L | **`simul8:cards` - the card scheme simulators (bank SIM-1, SIM-2, SIM-3, SIM-7, scheme services subset).** The ISO 8583 authorization flow, the ISO 20022 card transaction flow, the debit rail, the EMV wallet token service, and the scheme service endpoints (Visa DPS authorisation/clearing/STIP, Mastercard MDES token lifecycle). Protocol endpoints plus the deterministic scene scripts, extracted from `bank8-payments`. | Done |
| SIMUL8-10 | P1 | L | **`simul8:payments` - outbound payment schemes and bank rails (bank SIM-6).** The receiving scheme's `pacs.002` acknowledgement and `pacs.004` return over the ISO 20022 messages the bank already implements, plus the bank rail endpoints the bank's integrations exercise (SEPA credit transfer and instant, FedWire, SWIFT AGI). | Done |
| SIMUL8-11 | P1 | L | **`simul8:data` - identity verification, watchlist feed, collateral feed (bank SIM-5).** The ISO/IEC 18013-5 mobile document presentation (holder and verifier, approve/refer/reject), the sanctions/PEP watchlist snapshot and update feed, and the securities position and price feed the lending collateral endpoint accepts. | Done |
| SIMUL8-12 | P1 | L | **The operator console and SDUI admin pages.** A Flutter web app (`simul8-console`, one shared package rule: built on `sentin8/sentin8-flutter`) that calls `simul8:control` and each family service through Sentin8:BFF: simulator status, scenario picker, seeded-world editor, live message log, clock advance, reset, audit view. Each service also publishes SDUI admin pages so Sentin8:Dash shows the same state. | Done |
| SIMUL8-13 | P1 | L | **Migrate the consuming services off their in-service sandboxes.** `bank8-payments` loses the sandbox simulator modules and routes; `bank8-compliance` loses the identity simulator. Each counterparty service keeps its existing outside-party adapter and protocol unchanged: a sandbox environment's provider configuration resolves to the Simul8 simulator and the simulator answers that protocol. No consuming service imports Simul8 or calls its management API. The bank's existing sandbox tests move with the code. | Done |
| SIMUL8-14 | P1 | M | **Verification.** Unit tests for every deterministic scene script; integration tests for every protocol endpoint against a live schema; the platform and bank e2e journeys green with a sandbox environment configured to the simulator; `scripts/check-agents-md.sh simul8` clean; each service's `make build` warning-free. | Done |
| SIMUL8-15 | P2 | L | **Open: the remaining simulator catalogue.** Hospitality and commerce channels, enterprise vendor/monitoring sources, qualified remote signing, model providers, 3-D Secure ACS, card personalization bureaus, the HSM crypto boundary, credit bureaus, DNSBL and mail peers. One story per family as a counterparty needs it. | Open |
| SIMUL8-16 | P0 | M | **The per-environment opt-in surface.** Each environment configures a simulator exactly as it configures the real provider; an environment that configures none uses the real party or fails exactly as today. (a) `simul8:control` gains an `environment_configs` record per `(env_id, family)` holding the provider configuration the operator entered - the simulator endpoint, the outside party's identity the simulator presents, and the enable/disable switch - published over MemBus so no family service reads another schema; (b) the operator surface (console + SDUI) renders the same provider form an environment already uses for a real provider (post gateway row, push provider row, SMS modem row, ACME upstream directory, auth enterprise connection, payments integration), pre-filled with the simulator's endpoint; (c) each family service exposes a `GET /v1/provider-config` describing the rows its counterparty needs, so the form is declared by the family and not hardcoded in the console; (d) the safety interlock reads the opt-in: a simulator with no configured counterparty in the environment answers with the party's own authentication/404 rather than pretending. Design: design §4.5, §4.4; `simul8/DESIGN.md` §4. | Done |
| SIMUL8-17 | P1 | L | **`simul8:markets` - the market venue and order-entry outside world (MKT-1..MKT-5).** The venue side of the markets vertical: the ITCH-style venue feed over a length-prefixed TCP socket and the IDC newline-delimited feed (`trade8:feed`), the FIX 4.2 venue/broker session acceptor (logon, sequence, heartbeat, resend, execution report - `trade8:router`, `exchange8:sor`), the FIX order-entry counterparty that places orders at the gateway (`exchange8:gateway`), the OUCH 3.1 order-entry venue (`trade8:router`), and the venue data feeds (ITCH/MoldUDP64/SoupBinTCP/STAMP/crypto - `exchange8:vfeeds`). Deterministic scripted price paths and order answers; extracted from `trade8:feed`'s in-service market data simulator (SIM-4) which is removed from the trade8 service. | Done |
| SIMUL8-18 | P1 | L | **`simul8:clearing` - the clearing house, custodian and regulatory portal outside world (MKT-6..MKT-8).** The post-trade outside parties: the clearing house / CCP file and novation surface (CDS, SIS, Fortis, netting CSV - `exchange8:settlement`, `exchange8:clearing`), the crypto custodian custody-balance and settlement-leg surface (`exchange8:settlement`), and the regulatory reporting portals (IIROC, CAT, MiFIR, FCA, EMIR, Dodd-Frank) accepting a formatted report and returning an acknowledgement or a rejection (`exchange8:regulatory`). | Done |
| SIMUL8-19 | P1 | M | **`simul8:openbanking` - the open-finance data recipient (DATA-6).** The data recipient of the open-finance vertical: an FDX v6 recipient client that starts a consent through the OAuth ceremony, waits for the grant, and then reads accounts, transactions and payment networks and initiates a money movement, plus the OBL (UK/EU) consent and account-access journey. Speaks the FDX v6 wire the openfin8 providers expose (`openfin8:*`). | Done |
| SIMUL8-20 | P1 | M | **The public website (`simul8-site`) and public source repositories.** `Simul8-dev/simul8-site` is the extension's Docusaurus site on the shared `@sentin8/site-engine` at `simul.sentin8.dev`: the control plane and the twelve simulator families as product dossiers (harvested DESIGN/BUSINESS/SECURITY plus each unit's `PRODUCT.md`), the operator console app page, the SDK page, the extension's own invariants on the security page, developer and sample pages, and the interactive API reference generated from each service's `docs/openapi.json`. Every `Simul8-dev` repository is public and on `main`, so the harvest reads each unit at build time; `simul8` joins the engine's `ALL_SITES` roster (with its `host` override) so the navbar dropdown and footer list it on every sibling site; the service specs identify themselves (title, description, struct name) instead of reusing one service's. Design: `design/sentin8-websites-design.md` §4.5, §4.6, §5, §6. | Done |

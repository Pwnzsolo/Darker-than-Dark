# Executive Report · Foundation Phase

2026-12-20 · From: Lead Architect (Claude) · To: Michael, Creative Director

All detail lives in `docs/`. This page is the summary and the decisions I need from you.

## 1. Recommended engine and stack
**Unreal Engine 5.9, C++ first, Gameplay Ability System, dedicated Linux servers, self-hosted Nakama backend with a PostgreSQL item ledger, Git + LFS on a private GitHub repo.**

- UE gives the lighting, fog and fidelity you asked for, plus a mature server-authoritative multiplayer model. Free until $1M lifetime revenue per product, then 5%.
- C++ over Blueprints because AI agents can read, review and test text; they cannot reliably edit binary Blueprint files.
- UE 5.9 ships an experimental **Unreal MCP** plugin that lets Claude Code drive the editor on your PC. Useful dev tooling, not something we depend on for shipping.
- Unity 6, Godot 4 and a custom engine were evaluated and rejected (fidelity, tooling, time). Details: TECHNICAL_ARCHITECTURE §1.

## 2. Agent organization (honest version)
- **Lead (me):** architecture, design, review, integration, QA standards.
- **PC session:** a Claude Code session on your PC. The *only* place Unreal can build and run, because the cloud machines have no GPU.
- **Gameplay worker** and **Online worker:** cloud threads writing C++ and backend code in Git branches, started at M0/M1.
- **Design & data:** short-lived sub-agents on demand.
- Max 2 workers at once. More would just queue behind the single PC. See AGENT_DIRECTORY.md.

## 3. Initial architecture
Client sends intent only → dedicated raid server owns all combat, inventory and extraction → backend owns persistent items through an **escrow ledger** (loadout locked when you queue, committed once on extraction, every item has a unique ID). This is the anti-duplication core. See TECHNICAL_ARCHITECTURE §3.

## 4. Roadmap and first playable
I moved multiplayer into the very first prototype. Retrofitting it later is the most expensive mistake in this genre.

| Milestone | Content | Rough time |
|---|---|---|
| M0 Foundation | Repo, PC toolchain, empty project, backend skeleton | ~2 weeks |
| **M1 First Blood** (first playable) | Dedicated server + 4 clients, Warrior, one enemy, chests, inventory, death/loot body, one extraction | ~4–6 weeks |
| M2 First Raid | Full queue → raid → stash loop, persistence, greybox map, Rising Murk | ~6–8 weeks |
| M3 Four Paths | All four classes, full equipment and loot | ~8–10 weeks |
| M4 Vertical Slice | One map at final quality, boss, audio, UI, 18-player cloud test | ~10–14 weeks |

**M4 is the go/no-go gate** for spending on art, a Steam page and public playtests.

## 5. Complexity and major risks
Realistically, ~8–10 months to a vertical slice, and a commercial Early Access release is a multi-year effort that will need some budget for art and audio. Top risks:
1. **Art pipeline.** AI 3D tools are not production-ready for characters, weapons and armour. Plan on asset-store kits now and contract artists after M4.
2. **Engine bottleneck.** All Unreal work runs on your PC; when it's off, engine work stops.
3. **Title / IP proximity.** "Darker than Dark" is very close to "Dark and Darker". The Nexon v. Ironmace case was decided on trade secrets, not genre, but a confusingly similar name invites trouble. I recommend a distinct commercial title.
4. **Player population.** Extraction games die without enough concurrent players.
5. **Item duplication and cheating.** Handled by architecture, but must be tested hard.

Server cost estimate: about 1.5 vCPU per 18-player raid at ~$0.069/vCPU-hour on Edgegap is roughly **$0.10 per raid-hour**; 1,000 concurrent players ≈ $4–6k/month at full load. Re-measured at M4.

## 6. What needs you
| Item | Cost | When |
|---|---|---|
| Keep your PC online and approve a Remote Control session for setup | Free | M0 |
| Install Unreal Engine 5.9 via Epic Games Launcher (Epic account) | Free | M0 |
| Visual Studio Community + C++ game workload | Free | M0 |
| Approve a private GitHub repo (I can create it); Git LFS storage beyond the free quota | Likely a few $/month, confirm before buying | M0 |
| Edgegap account for cloud server tests | Free trial, then pay-per-use | M4 |
| Steamworks (app fee $100), trademark check for the title | Paid | Before any public announcement |
| Asset budget decision | Your call | M3–M4 |

## 7. First creative decisions for approval
1. **Camera perspective:** ✅ Decided: first-person and third-person over-the-shoulder, switchable, with anti-peek visibility rules.
2. **Commercial title:** ✅ WIP title is **Lewter**. Trademark check before any public use.
3. ✅ (provisional) **Signature identity:** Light & Dark as a core system, the Rising Murk, and physical extractions (Lift, Rope Climb, Sealed Gate, Last Light). GDD §2–6.
4. ✅ **Setting:** the sunken kingdom of Vael and the Lanternhold hub. GDD §3.
5. ✅ **Business model:** buy-to-play at $10 or less, cosmetics and fun extras only, money never affects gameplay.

Sources: [UE 5.9 EULA](https://www.gamingonlinux.com/2026/12/epic-games-get-more-generous-with-the-new-unreal-engine-5-9-eula/page=1/) · [UE royalties](https://pcgamer.com/unreal-engine-games-no-longer-owe-royalties-on-their-first-dollar1m-in-revenue) · [Unreal MCP docs](https://dev.epicgames.com/documentation/unreal-engine/unreal-mcp-in-unreal-editor) · [Iris status](https://dev.epicgames.com/documentation/en-us/unreal-engine/introduction-to-iris-in-unreal-engine) · [Edgegap pricing](https://edgegap.com/pricing) · [Nexon v. Ironmace ruling](https://www.koreatimes.co.kr/business/companies/20260430/supreme-court-sides-with-nexon-in-trade-secret-dispute-with-ironmace) · [UE 5.8 features](https://pcgamer.com/software/unreal-engine-5-8-launches-with-improved-terrain-and-vegetation-tools-a-lumen-lite-option-for-faster-global-illumination-and-for-the-times-we-now-live-in-an-open-standard-plugin-for-llm-systems/)

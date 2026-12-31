<!-- Local copy of the Claude Doc "Diggem game design" (https://claude.ai/artifact/6sCHhRRT1xixFjBmNLzVQ3), rev 15, 2026-12-30. The doc is the source of truth. -->

# Diggem game design
·

## Design rules
Every choice below follows these seven rules. When a later idea breaks one, the idea loses.
**One loop.** Prospect, hand mine, shape the ground, automate, deliver. Every system feeds that loop or is cut.
**The hand tool never retires.** Only the player can prospect, shape terrain and extract the most valuable ore at full yield.
**One new idea per tier.** Each tier teaches one thing and adds one hazard, never two.
**Hazards have a place and a counter.** Each hazard belongs to one part of the world and is solved by something the player builds. Hazards interrupt work. They never destroy it.
**No fail state, no combat, no hunger.** Falling behind makes the planet rougher, not the game lost.
**Few resources, each with one job.** Seven ores and rubble. All items are solids on conveyors. No pipes or fluids.
**Clean numbers.** Everything is per minute. Rates double per machine mark. Recipes use small whole ratios.
All numbers in this document are first-pass values to be tuned in play. Names of places and things are working names.

## Lore
The lore exists to explain three things: why here, why alone, and why deliveries never stop.
**The Hollow.** A black hole at the edge of settled space that grows faster than physics says it should. Nobody knows why. It is not an enemy with a plan. It is a fact. It also, against all sense, sometimes gives things back.
**The Lattice.** A ring of stations around the Hollow, joined by beams, that holds a containment field. The field slows the growth. It does not stop it. The field burns out its own hardware, so the Lattice needs a constant supply of parts.
**Brink.** The last rocky planet before the Hollow. Its tides are so violent that the crust flexes, cracks and heats. That stress forms Shearite, a crystal that bends gravity and forms nowhere else. The Lattice cannot run without it. This is why the factory is here and not somewhere safe.
**The player.** A contract miner, called a Breaker, working for the Containment Authority. Brink is too dangerous to staff, so the Authority sends one person and a landing pod at a time. Earlier Breakers left abandoned outposts across the planet.
**Lattice Control.** A dispatcher on the stations who issues contracts and reacts to deliveries. Dry, tired and practical. This is the only voice in the game.
**The arc.** Each tier, the player’s parts let the Lattice close one more segment of the field. The final project, the Keystone, closes it. The Hollow stops growing. Whether it stays stopped is left open, and contracts continue as an endless mode.
**How it is told.** Short radio lines on contract events, and logs found in abandoned outposts. No cutscenes.

## Environment
Three hazards, each tied to a place, each with a built counter. A fourth system, Strain, links them to deliveries. Ejecta, the random events, have their own section below.
| Hazard | Where | Arrives | What it does | Counter |
| Storms | Surface only | Tier 1 | Lasts 3 minutes, with 2 minutes of warning. Outdoor machines can trip and stop until reset. Suit integrity drains to zero in 60 seconds in the open. | Grounding masts protect machines within 40 m. Any roof or tunnel protects the player. |
| Quakes | Everywhere | Tier 2 | Lasts 20 seconds. Machines on unbraced ground jam until reset. Opens fissures along fault lines that expose new ore pockets. | Bracing piles under pads. Fissures are a reward, not a cost. |
| Heat | Below 60 m | Tier 3 | Suit overheats after 3 minutes below 60 m. Machines below 150 m need a heat sink fitted. | Suit cooling I (safe to 150 m) and II (no limit). Geothermal taps turn deep heat into power. |

**Strain** is a meter from 0 to 100 that stands for how hard the Hollow is pulling on Brink.
It rises 1 point every 3 minutes and falls 10 points with every cargo launch.
At 0, storms come every 30 minutes and quakes every 60. At 100, storms come every 10 minutes and quakes every 20.
Higher Strain also makes quake fissures richer, so a player who falls behind gets a rougher planet and more ore to recover with.
The Hollow looks larger in the sky as Strain rises. This is the only way the game shows it.
**Suit failure** sends the player back to the pod and leaves their inventory in a crate where they fell. Nothing is lost.
**Left out on purpose:** creatures, hunger, oxygen, and terrain collapsing on the player’s work. Players of Satisfactory name hostile fauna among their top complaints, and a hazard that undoes building is resented more than one that pauses it.

## Ejecta
Now and then the Hollow throws something back out, and it lands on Brink. Ejecta are random events that pull the player away from the base for a short trip with a clear payoff. None of them involve combat, and none can land on or damage anything the player built.
| Type | Share | From | What lands | Reward | Risk |
| Ore fall | 50% | First launch | A boulder of 1,000 to 3,000 units of an ore the player can already process, half buried in a crater. From Tier 4, one in four is 500 units of Shearite. | The ore, dug out by hand or with a drill | None beyond the trip |
| Supply pod | 30% | First launch | Cargo the Hollow swallowed long ago: lost Lattice shipments and other Breakers’ gear | Delivery parts worth 5% of the current contract. One pod in five holds a tool head or inventory slots instead, plus a log. | None beyond the trip |
| Anomaly | 20% | Tier 4 | A fading shard of raw Shearite, 600 units, that bends gravity within 40 m | Whatever is dug out before it fades, at full yield by hand. Clearing it all removes 20 Strain, the same as two launches. | It loses 10% a minute and is gone in 10. Inside its field the player moves slowly and jump jets fail. Left alone, it adds 5 Strain when it burns out. |

**How an event runs**
A streak crosses the sky from the Hollow and Lattice Control calls it in. A marker appears on the compass.
It lands 60 seconds later, 200 to 600 m from the pod and never within 100 m of a pad or machine.
Ore falls and supply pods stay until claimed. Only anomalies are timed.
At most three unclaimed ejecta exist at once.
**How often.** One every 40 minutes at Strain 0, rising to one every 20 minutes at Strain 100. A player who falls behind gets more of them, which fits the rule that a rougher planet also gives more to recover with.
**Why the sizes are small.** An ore fall is under two hours of one Mk1 drill, against deposits of 9,000 to 250,000 units. A supply pod turns up about once every 100 minutes and covers 5% of a contract. Ejecta are a treat and a reason to explore. They are never a supply line that replaces mining.
**Why it fits the story.** Things do not come out of black holes, and everyone in the setting knows it. That the Hollow returns what it took, sometimes with logs that should not exist yet, is the game’s central mystery. No new ore is added. The rare prize is Shearite, which keeps the list at seven.

## Ores and materials
Seven ores plus rubble. Each ore has one job, one depth band and one hardness, and hardness decides which hand tool can cut it.
| Resource | Depth | Hardness | First used | Job |
| Rubble | Anywhere | 1 | Tier 0 | Waste rock from hand digging. Used as fill to raise ground, and crushed into aggregate for pads. |
| Ferrite | Surface to 60 m | 1 | Tier 0 | Iron. Structure of everything. |
| Cuprite | Surface to 60 m | 1 | Tier 0 | Copper. Everything electrical. |
| Cinderite | Surface to 40 m | 1 | Tier 0 | A yellow-green crystal that burns. Fuel for smelters and burner generators from the first minute, and for steel later. Takes the place of coal. |
| Quartz | 20 to 150 m | 2 | Tier 2 | Glass, which makes circuits and lenses. |
| Titanite | 60 to 150 m | 3 | Tier 3 | Titanium for heat-proof parts. |
| Osmite | Below 150 m | 4 | Tier 4 | Osmium, a dense metal for Lattice anchors. |
| Shearite | Never in the rock: only in ore falls from the Hollow, from Tier 4 | 4 | Tier 4 | The gravity crystal. The reason the outpost exists. It lands on the surface, so a factory buried out of the sky's reach can't get it. |

**Deposits are finite volumes.** One cubic metre of ore rock yields 10 units.
| Deposit size | Volume | Units | Lasts one Mk1 drill |
| Small | 900 m³, about 12 m across | 9,000 | 5 hours |
| Medium | 5,000 m³, about 21 m across | 50,000 | 28 hours |
| Large | 25,000 m³, about 36 m across | 250,000 | 139 hours |

Deposits get larger with depth and with distance from the landing site.
Shearite only comes in small pockets of 500 to 2,000 units.
Quake fissures add new pockets of 5,000 to 20,000 units for the whole game, so the planet cannot be mined out.
**Shearite is delicate.** Hand mining with the precision head recovers all of it. Automated harvesters recover half. This gives hand mining a job in the late game and gives the player a real choice between time and waste.

## Hand tools and mining
The hand tool is called the Breaker. It digs about as fast as one drill of the same tier, so it always matters for shaping ground and never competes with a field of drills for bulk ore.
| Tool | Unlocked | Cuts hardness | Dig rate | Ore rate |
| Breaker Mk1 | Tier 0 | 1 | 2 m³/min | 20/min |
| Breaker Mk2 | Tier 1 | 2 | 4 m³/min | 40/min |
| Breaker Mk3 | Tier 3 | 3 | 8 m³/min | 80/min |
| Breaker Mk4 | Tier 4 | 4 | 16 m³/min | 160/min |

**Modes**, all on the one tool:
**Excavate.** Removes terrain. Ore goes to the inventory or a nearby hopper. Plain rock becomes rubble in the tool’s canister, and is discarded when the canister is full.
**Fill.** Spends rubble to raise ground, for ramps and causeways.
**Level.** Flattens ground to the build grid so pads and machines can sit on it.
**Precision head** (Tier 4). Half the dig rate, small radius, full Shearite yield.
**Wide head** (found in outposts). Double radius for bulk clearing.
**Survey scanner.** A ping shows ore within range as colored bands on the rock. Range is 25 m at Tier 0, 50 m at Tier 2 and 100 m at Tier 4. It shows where ore is, not how the vein runs. Finding that takes a test cut.
**Portable hopper.** A bin that holds 500 units. The Breaker feeds it directly from 10 m away, and it has a conveyor port. It is the bridge between hand mining and the first conveyor.
**What only the hand tool does:**
Prospecting with test cuts.
Opening a rock face so a drill can be set against it.
Cutting the ramps, trenches and tunnels that conveyors follow.
Full-yield Shearite.
**Decided against:** a tool heat meter and carry weight. Both appeared in concept art. Each adds waiting without adding a decision.

## Machines and recipes
Every machine in the game, by tier. A hazard’s counter always unlocks in the same tier as the hazard.
| Machine | Tier | What it does | Rate | Power | Build cost |
| Landing pod | 0 | Hand-crafts any Tier 0 part. Supplies 25 kW. | 10/min | +25 kW | Given |
| Smelter | 0 | One ore into ingots or glass | 30 in/min | 10 kW | 15 plate, 10 wire |
| Fabricator | 0 | One ingot type into a part | 30 in/min | 15 kW | 20 plate, 20 wire |
| Conveyor Mk1 | 0 | Moves items | 60/min | None | 1 plate per 2 m |
| Pad | 0 | A 4 m by 4 m build surface on levelled ground | None | 4 aggregate |
| Drill Mk1 | 1 | Mines an exposed ore face within 6 m | 30/min | 10 kW | 20 plate, 10 rod, 20 wire |
| Burner generator | 0 | Burns 3 cinderite a minute, only while the grid wants power | +10 kW in the alpha (the doc scale is +50 kW) | 10 ferrite ore, 6 cuprite ore, 10 rock |
| Crusher | 1 | Rubble into aggregate | 30 in/min | 5 kW | 15 plate, 10 rod |
| Assembler | 1 | Two inputs into one part | 10 out/min | 30 kW | 30 plate, 20 rod, 40 wire |
| Grounding mast | 1 | Storm cover for machines within 40 m | None | 10 rod, 20 wire |
| Launch pad | 1 | Sends 250 items to the Lattice per launch | 50 kW | 100 plate, 100 rod, 200 aggregate |
| Foundry | 2 | Two inputs into an alloy | 30 out/min | 40 kW | 50 plate, 30 rod, 20 field brace |
| Drill Mk2 (crawler) | 2 | Follows a vein up to 30 m by itself | 60/min | 25 kW | 20 steel, 10 motor, 10 circuit |
| Conveyor Mk2 | 2 | Moves items | 120/min | None | 1 steel per 2 m |
| Bracing pile | 2 | Quake cover for one pad | None | 5 steel, 10 aggregate |
| Arc smelter | 3 | Titanite and osmite into ingots | 30 in/min | 60 kW | 40 steel, 20 motor, 20 circuit |
| Integrator | 3 | Three inputs into one part | 5 out/min | 80 kW | 50 steel, 30 motor, 30 circuit |
| Geothermal tap | 3 | Power from hot rock, placed at 150 m or deeper | +400 kW | 60 steel, 40 heat sink, 20 motor |
| Drill Mk3 (bore) | 4 | Follows a vein up to 100 m | 120/min | 60 kW | 40 titanium, 20 motor, 10 processor |
| Conveyor Mk3 | 4 | Moves items | 240/min | None | 1 titanium per 2 m |
| Crystal harvester | 5 | Mines a Shearite pocket at half yield | 30/min | 60 kW | 40 osmium, 20 processor |
| Shear reactor | 5 | Burns 1 Shearite a minute | +2,000 kW | 100 osmium, 50 heat sink, 50 processor |
| Cargo lift | 3 | Vertical conveyor for shafts | 120/min | 5 kW | 2 steel per metre |

**Building rules**
The build grid is 2 m. Machines sit on levelled ground or in frames. Frames bolt onto any rock face, may clip a little into it, and stay put once placed even if the rock around them is dug away (see The loop to Tier 4).
Conveyors follow the ground and span gaps of up to 12 m.
Taking a machine down refunds everything. Rearranging is free.
**Recipes.** Ore cost is the number of raw ore units inside one item.
| Item | Machine | Recipe | Ore cost |
| Iron ingot | Smelter | 1 ferrite → 1 | 1 |
| Copper ingot | Smelter | 1 cuprite → 1 | 1 |
| Aggregate | Crusher | 1 rubble → 1 | 0 |
| Iron plate | Fabricator | 3 iron ingot → 2 | 1.5 |
| Iron rod | Fabricator | 1 iron ingot → 1 | 1 |
| Copper wire | Fabricator | 1 copper ingot → 2 | 0.5 |
| **Field brace** | Assembler | 2 plate + 2 rod → 1 | 5 |
| Steel | Foundry | 2 iron ingot + 1 cinderite → 2 | 1.5 |
| Glass | Smelter | 2 quartz → 1 | 2 |
| Circuit | Assembler | 2 wire + 1 glass → 1 | 3 |
| Motor | Assembler | 2 steel + 4 wire → 1 | 5 |
| **Relay unit** | Assembler | 2 circuit + 1 field brace → 1 | 11 |
| Titanium | Arc smelter | 2 titanite → 1 | 2 |
| Osmium | Arc smelter | 4 osmite → 1 | 4 |
| Composite panel | Assembler | 1 titanium + 1 glass → 1 | 4 |
| Heat sink | Assembler | 2 titanium + 2 copper ingot → 1 | 6 |
| **Emitter housing** | Integrator | 2 composite + 2 heat sink + 1 relay unit → 1 | 31 |
| Shear lens | Assembler | 1 shearite + 4 glass → 4 | 2.25 |
| Processor | Assembler | 2 circuit + 1 shear lens → 1 | 8.25 |
| **Field emitter** | Integrator | 1 emitter housing + 2 shear lens + 2 processor → 1 | 52 |
| **Anchor core** | Integrator | 2 field emitter + 6 osmium + 2 processor → 1 | 144.5 |

Items in bold are the parts delivered to the Lattice. Each one uses the previous tier’s delivery part, so old production lines stay useful.

## Cost and rate math
Five rules produce every number in the tables above and below.
**Rates double, power costs more.** Each machine mark doubles throughput and uses 2.5 times the power. Drills run 30, 60 and 120 a minute on 10, 25 and 60 kW. Conveyors carry 60, 120 and 240. A bigger machine saves space, not power.
**Hand rate tracks drill rate.** The Breaker mines about as fast as one drill of its tier, at 20, 40, 80 and 160 a minute. One player is never a substitute for ten drills, and is never useless next to one.
**Ore cost is the price of everything.** An item’s ore cost is the raw ore inside it. Delivery parts cost 5, 11, 31, 52 and 144.5. That is a rise of two to three times per tier, with no single jump larger than three.
**Machines are cheap and refundable.** A build cost uses at most three part types, from the current tier or the one before. The cost is small next to what the machine processes, and it comes back in full when the machine is removed.
**Contracts are sized in machine-hours.** A contract is the amount a small, sensible production line finishes in two to four hours.
**Contract sizing**
| Tier | Delivery part | Quantity | Total ore | Reference line | Run time | Ore intake | Launches |
| 1 | Field brace | 1,000 | 5,000 | 1 assembler | 1.7 h | 50/min | 4 |
| 2 | Relay unit | 2,000 | 22,000 | 2 assemblers | 1.7 h | 220/min | 8 |
| 3 | Emitter housing | 3,000 | 93,000 | 4 integrators | 2.5 h | 620/min | 12 |
| 4 | Field emitter | 4,000 | 208,000 | 4 integrators | 3.3 h | 1,040/min | 16 |
| 5 | Anchor core | 2,500 | 361,250 | 2 integrators | 4.2 h | 1,445/min | 10 |
| 6 | Keystone project | See Missions | 198,500 | Existing lines | 1 |

The whole campaign consumes about 890,000 units of ore in deliveries. That is three to four large deposits, before counting machines and work orders.
**Shearite budget.** A field emitter holds 1 Shearite and an anchor core holds 2.5. Tier 4 needs 4,000 units in total, which is 50 minutes of precision mining spread over the tier. Tier 5 needs 6,250, which is why the half-yield harvester unlocks there.
**Power check, Tier 1.** One brace line is 2 drills, 2 smelters, 2 fabricators and 1 assembler, which draws 100 kW. The pod gives 25 kW, so the line needs 2 burner generators and 10 cinderite a minute.
**Strain check.** Strain rises 20 points an hour and each launch removes 10. Two launches an hour, which is 500 parts, holds it level. Every reference line above delivers at least 600 parts an hour.

## Tech tree
Six tiers and a final project. A tier opens when the previous tier’s contract is delivered. Inside a tier, work orders unlock individual machines and tools.
| Tier | Name | Teaches | New ores | New hazard | Contract |
| 0 | Landfall | Hand mining, smelting, the first conveyor | Ferrite, cuprite, rubble | None | Three hand-ins at the pod |
| 1 | Foothold | Drills, power, two-input parts, shipping | Cinderite | Storms | 1,000 field braces |
| 2 | Steelworks | Alloys, longer chains, digging to 60 m | Quartz | Quakes | 2,000 relay units |
| 3 | Deep cut | Three-input parts, vertical logistics, deep power | Titanite | Heat | 3,000 emitter housings |
| 4 | Fault line | Prospecting faults, precision hand mining | Osmite, Shearite | Anomalies | 4,000 field emitters |
| 5 | Anchor | Scale, and the choice between hand yield and automation | None | None | 2,500 anchor cores |
| 6 | Keystone | One large project using every line | None | None | The Keystone |

**Work orders.** The player pays parts at the pod and gets the unlock at once.
| Tier | Cost | Unlocks |
| 0 | 20 iron ingot | Smelter, fabricator |
| 0 | 30 plate, 30 wire | Conveyor Mk1, portable hopper, pad |
| 0 | 50 plate, 50 wire, 20 aggregate | Comms link, which opens Tier 1 |
| 1 | 100 plate, 100 rod | Drill Mk1, burner generator |
| 1 | 150 plate, 200 wire | Assembler, crusher |
| 1 | 50 field brace | Breaker Mk2, grounding mast |
| 1 | 100 field brace, 200 aggregate | Launch pad |
| 2 | 100 field brace, 200 rod | Foundry |
| 2 | 200 steel, 100 glass | Conveyor Mk2, scanner range 50 m |
| 2 | 100 motor, 100 circuit | Drill Mk2, bracing pile |
| 2 | 50 relay unit | Jump jets, for climbing out of pits |
| 3 | 200 steel, 100 motor, 100 circuit | Arc smelter, suit cooling I |
| 3 | 200 titanium, 100 relay unit | Integrator, Breaker Mk3 |
| 3 | 100 composite panel, 100 heat sink | Geothermal tap, cargo lift |
| 4 | 200 titanium, 100 osmium | Breaker Mk4, precision head |
| 4 | 100 processor, 100 heat sink | Drill Mk3, conveyor Mk3 |
| 4 | 100 emitter housing | Suit cooling II, scanner range 100 m |
| 5 | 200 osmium, 100 processor | Crystal harvester |
| 5 | 100 field emitter, 200 osmium | Shear reactor |

Work orders are the only currency for unlocks. There is no separate research resource.

## Missions
There are three kinds of goal, and the player always has one of each available.
**The contract.** One per tier, issued by Lattice Control. Deliver the tier’s part by cargo launch, 250 at a time. Finishing it opens the next tier and closes a segment of the Lattice in the sky.
**Work orders.** Short goals inside a tier that unlock specific machines and tools. Listed under Tech tree.
**Outposts.** Abandoned sites left by earlier Breakers. Each holds a log and one reward: a tool head, inventory slots, or a cache of parts. They are optional and found by exploring.
**Falling behind.** There is no deadline. If launches slow down, Strain rises, storms and quakes come more often, and fissures get richer. The player can always recover.
**The Keystone** is the final project. It is delivered through the launch pad like any contract:
500 anchor cores
2,000 field emitters
5,000 osmium
1,000 shear lenses
When it launches, the Lattice closes, Strain drops to zero and stays low, and the credits run. After that, Lattice Control issues repeating contracts of rising size for players who want to keep building.

## Pacing and rewards
The campaign targets about 36 hours. Comparable games run far longer, and pacing is among the most common complaints about them.
| Tier | Target time | The reward the player feels |
| 0 | 30 minutes | The first conveyor carries ore the player dug by hand |
| 1 | 2 hours | Drills take over bulk mining. The first rocket leaves. |
| 2 | 4 hours | Drills advance by themselves. The base is storm-proof and quake-proof. |
| 3 | 6 hours | Free power from the deep. Hard rock opens up. |
| 4 | 8 hours | The first Shearite. The tool cuts anything. |
| 5 | 10 hours | A reactor that runs on the crystal. The factory at full scale. |
| 6 | 6 hours | The Lattice closes. |

**Rewards come on four clocks**, so something good is always close:
**Seconds.** Rock breaking, ore banding in the cut, the hopper filling.
**Minutes.** A work order paid, a new machine placed.
**An hour or so.** A launch. Strain drops and the sky calms.
**Several hours.** A contract done. A new tier, a new depth, a visible change to the Lattice.
**Each tier removes a chore from the one before.** Drills end bulk hand mining. Crawlers end moving drills. Masts and piles end resetting machines. Geothermal ends hauling cinderite. The player’s time moves to the next interesting problem and the hand tool stays for the jobs only it can do.

## What comparable games taught us
Each decision above traces to something another game got right or wrong. Sources were read on 20 December 2026.
| Game | What the source shows | What Diggem does with it |
| Satisfactory | Tiers are gated by deliveries to a space elevator, and early unlocks cost a few hundred basic parts (milestones, Project Assembly). | Same proven structure: contracts gate tiers, work orders cost 20 to 200 parts. |
| Satisfactory | Miners double per mark at 60, 120 and 240 a minute while power triples at 5, 15 and 45 MW (miner page). | Rates double per mark and power rises 2.5 times. |
| Satisfactory | Reviewers praise first-person building and exploration, and find hand-connecting every machine dull (PC Gamer). Player reviews most often complain of late-game performance, pacing, hostile fauna and power management (review summary). | A 36-hour campaign, no creatures, three simple power sources, and outposts that reward exploring. |
| Foundry | Voxel terrain is its most praised feature, yet it is often called a weaker Satisfactory (review summary). One review scored it 64 and called the voxels a novelty and not a feature (Game8). Players also found resource nodes too sparse. | The closest warning. Terrain has to change how the game is played, which is why drills need opened faces and nothing floats. Deposits are generous. |
| Factorio | The developers called one science pack a huge difficulty spike because it cost about 4.5 times the two before it combined, and cut it (Friday Facts 275). | Delivery parts rise two to three times per tier and never more. |
| Factorio | Manual mining runs at the same 0.5 a second as an electric drill, and ore patches are finite (mining page). | The Breaker matches one drill of its tier. Deposits are finite. |
| Dyson Sphere Program | Finite veins are stretched by a repeatable upgrade that cuts ore use by 6% a level (wiki). | Diggem renews ore through quake fissures instead, so the fix is part of the world and not a menu. |
| Astroneer | Dug soil fills canisters and is destroyed when they are full. The same tool raises and flattens ground (terrain tool). A review’s main complaint was no real mid-game objectives (TechRaptor). | The Breaker’s excavate, fill and level modes and its rubble canister. A contract in every tier. |
| Deep Rock Galactic | The fun is players reshaping caves. The main complaint is getting lost in them (PC Gamer). | Terrain shaping is a core verb. The factory is on the surface and the Hollow hangs in a fixed part of the sky as a compass. |
| Techtonica | Players praise its story and progression and name slow excavation of cave walls as friction (review summary). | A light story through one voice, and a dig rate that doubles with every tool mark. |
| Stationeers | Alloys are simple pairs of ores, such as iron and coal for steel (ores page). | One alloy step, steel, with a two-input recipe and no gas or temperature conditions. |


## Prototype scope
The first playable build covers Tier 0 and the start of Tier 1. Its only job is to prove that digging by hand and then automating the same dig is fun.
**Build first**
Smooth terrain with the Breaker Mk1: excavate at 2 m³ a minute, fill and level.
Two ores, ferrite and cuprite, as finite volumes at 10 units per cubic metre, plus rubble and the canister.
The survey scanner ping at 25 m.
The pod, with hand crafting and the three Tier 0 hand-ins.
Portable hopper, smelter, fabricator, conveyor Mk1 and pad, at the rates and costs in the tables.
Drill Mk1 set against an exposed face, removing ore volume as it runs.
**Build next**
Power, with the pod’s 25 kW and the burner generator.
Assembler, field braces, the launch pad and the first contract.
One storm with the grounding mast.
**Questions the prototype must answer**
Does hand mining at 2 m³ a minute feel good, or slow?
Is setting a drill against a face a satisfying step, or a chore?
Can the terrain keep up on a GTX 1060 while several drills remove volume at once?
**Kept out of the prototype:** quakes, heat, Strain, ejecta, everything from Tier 2 up, the story, and co-op. The simulation stays separate from visuals so co-op can come later.

## The burner opening (added 2026-12-21)

Steve asked for more hand mining, smelting and power management at the start, and floated a yellow-green ore that machines burn. The alpha now opens with a burner phase, in the manner of Factorio's stone furnaces and burner drills and Stationeers' solid fuel generator.

- **One fuel ore, cinderite, in place of coal.** A second fuel ore next to coal would be two things doing one job. Cinderite is a yellow-green crystal, so it reads at a glance against orange ferrite and teal cuprite, which a black coal seam would not now that ore shows as crystals. It grows at the surface, within 20 m of the landing site, so fuel is part of the game from the first minute.
- **Smelters burn cinderite, not grid power.** One cinderite smelts four. A smelt takes 4 seconds. A smelter with ore and no fuel says so and waits.
- **The lander gives 2 kW.** A fabricator wants 5 kW, so on the lander alone it runs at 40%.
- **The burner generator is the first power.** It costs raw ore and rock, needs no work order, gives 10 kW and burns one cinderite every 20 seconds, only while something on the grid wants power.
- **The first delivery is 100 plate and 100 wire.** That is 200 ore to dig and smelt, 50 cinderite for the smelters and about 40 for a generator: around 25 minutes of hand work with two or three smelters. Solar and drill rigs then take the chore away, as "each tier removes a chore from the one before" asks.
- All three starting ores have a surface vein within 20 m of the landing site, each in a different direction.

## The loop to Tier 4 (added 2026-12-30)

Steve set out the loop the game has to complete before he playtests, on 2026-12-31. Where this section disagrees with the sections above, this section wins.

1. **Start by hand.** Hand mine, smelt and build the first machines, as in the burner opening.
2. **Orders grow like Satisfactory's.** Each rocket order needs more kinds of ore and more raw ore per item. Iron first, then iron and copper, then a third material, then a fourth.
3. **Deeper is richer, and harder.** Iron and copper at the surface are thin, scattered patches that run dry; the same bands thicken and join up with depth. New ores only lie deep. Rock gets harder with depth, and the way down is gear the factory builds, not a skill tree.
4. **Frames on the quarry wall.** Frames go on any rock face without levelling it. They clip a little into the rock and act as a static grid that stays put even if the rock around it is dug away. Machines mount in them, and a belt in a frame can turn to carry straight up or down, so a line runs up the wall from the ore to the rocket. This replaces the rule that nothing floats.
5. **Storms reach underground players through the surface.** Ion storms ground rockets (a loaded rocket waits for clear sky) and starve solar. The player is safe under rock, but the factory's output isn't.
6. **Shearite from Tier 4.** From Tier 4 the order also needs Shearite, which only lands on the surface in ore falls from the Hollow. That gives a reason not to bury everything.

Heat, more quakes and new hazards by depth are not part of this loop.

**Rock hardness by depth** (metres below the landing site): hardness 1 to 16 m, 2 to 40 m, 3 to 70 m, 4 below. An ore's own hardness counts where it is harder.

**Ores by depth.**
| Ore | Where | Hardness |
| Ferrite, cuprite | Everywhere; thin near the surface, about two to five times richer by 36 m down | 1 |
| Cinderite | Surface to 40 m | 1 |
| Lumenite | Below 12 m | 1 |
| Quartz | Below 18 m | 2 |
| Titanite | Below 42 m | 3 |
| Shearite | Only in ore falls, from Tier 4 | Dug by hand from the fall |

**Drills are gear.** The hand drill Mk2 to Mk4 are work orders paid with parts at the lander (U), each opening at a tier. Drill rigs cut with the best drill the factory has paid for.
| Drill | Opens at | Cuts | Work order |
| Mk1 | Start | Hardness 1, to 16 m | Carried |
| Mk2 | Tier 1 | Hardness 2, to 40 m | 30 plate, 20 rod, 30 wire |
| Mk3 | Tier 2 | Hardness 3, to 70 m | 20 circuits, 20 field braces |
| Mk4 | Tier 3 | Hardness 4, any depth; widest cut | 20 alloy struts, 10 relay units |

**Rocket orders.**
| Order | Worked at | Needs | Raw ore per item |
| 1 | Tier 0 | 150 iron plate | 1.5 (iron) |
| 2 | Tier 1 | 80 field braces, 160 copper wire | 2 (iron, copper) |
| 3 | Tier 2 | 80 circuits, 80 field braces | 5 (adds quartz) |
| 4 | Tier 3 | 60 alloy struts, 60 relay units | 11.5 (adds titanite, lumenite) |
| 5 | Tier 4 | 30 field emitters, 60 circuits | 14.5 (adds Shearite) |
After order 5 the last order repeats, half again larger each time.

**New parts.** Quartz smelts to glass (2 to 1). A circuit is 1 glass, 2 wire and 1 plate. Titanite smelts to titanium (2 to 1), pressed into titanium plate (2 to 1). An alloy strut is 2 titanium plates and a field brace. Shearite smelts to crystal (4 to 1). A field emitter is 1 Shearite crystal, 2 alloy struts and a circuit. The assembler builds any of these; R pins it to one.

**Shearite falls.** From Tier 4 half of all ore falls are Shearite, 160 to 320 units each, and falls come 40% more often.

# Clutch

A bright, arcade-style 2D dragon-breeding game. Same heart as Wyrmstead (hidden recessive genes you uncover by breeding, plus a market), but one clear screen where you watch everything happen: dragons fly to the nest, lay an egg, the egg wobbles and cracks in an incubator, the baby pops out and grows up in its pen, and the ranch island grows as you buy plots.

## Rules

- **Four genes**, each shown on a body part: Colour, Horns, Wings, Pattern. Every dragon carries two alleles per gene and shows the more dominant one. The other is hidden.
- Each gene has four alleles, most dominant first: two common, one rare (wild stock only rarely shows it but often hides it) and one **mythic**, which no wild dragon has. Mythic alleles only arise as mutations in eggs.
- Any two adults can breed (no sexes). Each parent passes one random allele per gene.
- **Hidden slot.** The player works out hidden alleles themselves. Each dragon card has a notes row per gene: click an allele to toggle ✗ (ruled out); when one is left it turns green. Nest odds are computed from these notes. The hatch card shows the baby next to both parents. The sim still runs full deduction internally (for the bot and tests), but the UI never shows it.
- **Sparkle eggs.** A mutation makes the egg sparkle: one copy of one gene becomes that gene's rare or mythic allele (odds in `data.gd`), but you don't know which gene or which kind. Breed it to find out.
- **Gene Lens** (upgrade): pay coins to read one hidden allele directly. Expensive, so test crosses are usually the smarter move.

## Loop

Buy wild dragons, put two in the nest, see the odds, breed, hatch, update your notes, sell or keep, buy upgrades. Pens are limited, so every keeper costs a slot.

## Market

- Each trait has a demand level that drifts daily. Selling a trait lowers its demand for a while, so spreading sales pays. Fads ("Gold is in fashion") double a trait for a few days.
- Order board: buyers ask for specific visible traits and pay far more than the market, before a deadline.
- Wild-dragon shop refreshes every day.

## Stakes

Every dragon eats each day. If you can't pay, the hungriest dragon flies away for good.

## Goal

Fill the Dragondex (all 16 traits seen on a dragon you own), then breed the **Legend**: a dragon showing all four mythic traits.

Numbers live in `scripts/sim/data.gd` only.

# DEMO-42: Stamp card screen

## Goal
Customers see how many stamps they collected at a shop and can redeem a reward when the card is full (10 stamps).

## Acceptance criteria
- **AC1** — Given a signed-in customer, when the stamp card opens, then collected stamps are shown in a 5×2 grid.
- **AC2** — Given 10 stamps, when the customer taps Redeem, then the reward is claimed and the card resets.
- **AC3** — Given the network fails, when the card loads, then an error with Retry is shown (error path).

## Design
Figma: https://www.figma.com/design/EXAMPLE/stamp-app?node-id=12-345

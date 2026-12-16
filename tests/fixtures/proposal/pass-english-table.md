<!-- expect: pass -->

# Gateway consolidation

Decision question: collapse three gateways into one by 2027-03. Hard constraints: budget <= 3M, no downtime.

| Option | Security | Residual risk | Cost | Delivery | Reversibility |
|---|---|---|---|---|---|
| O0 status quo | 1 | 1 | 5 | 5 | 5 |
| O1 minimal | 3 | 3 | 4 | 4 | 4 |
| O2 target | 5 | 4 | 2 | 2 | 3 |

Recommend O2: O0 leaves 23 unowned bypasses.
Rejected O0: unowned bypasses; rejected O1: default values differ across gateways.
Flip condition: move to O1 if the budget drops below 1M or the window shrinks to 8 weeks.
Residual risk: 3 cross-tenant bypasses, accepted by the architecture owner, review 2027-06.

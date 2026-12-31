# Is a model from more kinds of drawings better than icon model 0.1.0?

We expected yes on `pages` and `unseen`, for each kind of control. The answer is: better overall, worse for some kinds. So 0.1.0 stays in the add-on.

Five runs trained on a desktop GPU (RTX 4090), and `tune` measured each. `setup.json` holds the steps, the minutes and the results. **Both** is the harmonic mean of found and right over all controls. `runs.csv` holds each count for the three models that saw the other sets.

| Set | true | both: 0.1.0 | c20 | b30 | click: 0.1.0 | c20 | b30 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `unseen` | 232 | 53.8 | 57.7 | 64.1 | 94.8% | 90.1% | 94.0% |
| `pages` | 2774 | 80.9 | 83.4 | 81.9 | 95.9% | 95.6% | 95.1% |
| `test` | 12008 | 92.9 | 98.0 | 99.3 | 97.5% | 99.1% | 99.5% |
| `symbols` | 7194 | 99.2 | 97.8 | 100.0 | 99.7% | 99.4% | 100.0% |

`c20` began with random numbers and saw nothing that Apple drew on purpose. `b30` began with the weights of the base and also saw AppKit controls.

## Why neither goes into the add-on

- **c20.** Icons found in `unseen` fell from 81.0% to 69.6%, and fields from 96.3% to 66.7%.
- **b30.** In `pages`, 10.1% of its checkboxes are right, against 37.1% before. 148 wrong ones lie where the page names no control. Most of these are the dotted lines of a folder tree. Radio buttons fell from 42.9% to 14.6% right: 99 of 140 wrong ones lie on a true icon, mostly an empty ring in a side bar. In `unseen`, 7 of 27 fields are called a button.

## What weakens this result

- We measured two candidates on `pages` and `unseen`, not one. `c20` came first, because its license is simpler, although `b30` was better on `tune`. `b30` came after we had seen the numbers of `c20`. Both were trained before.
- We then looked at the wrong checkboxes and radio buttons of `b30` in `pages`, and counted those in `unseen` without looking at the pictures. No training followed.
- `unseen` has 27 fields and 30 buttons, and its pages share parts. A few controls move a percentage by many points.
- The pictures of `a10`, `s20` and `b30` had a dot for passwords that two of our fonts lack, so macOS drew it from a font of its own. The pictures of `s60` and `c20` do not have it.

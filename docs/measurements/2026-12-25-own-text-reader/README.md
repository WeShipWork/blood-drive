# Does the add-on read as well without macOS?

On Linux no text reader is always there. So the vision add-on has one of its own: the PP-OCRv5 models, run in pure Blood. We expected it to miss more texts than Vision, the reader of macOS. The answer is: it reads about as many. It read more on three sets and fewer on `pages`.

Both readers ran in the same program on the same Mac, over the same 488 pictures. **Read whole** is the share of true texts that came back with every letter.

| Set | true | Vision | ours |
| --- | ---: | ---: | ---: |
| `unseen` | 1245 | 94.7% | 95.8% |
| `pages` | 3432 | 98.5% | 97.9% |
| `symbols` | 4043 | 98.1% | 99.9% |
| `test` | 9554 | 96.6% | 98.1% |

The icon model also ran in two ways: in Core ML beside Vision, and in pure Blood beside our reader. Over all kinds of controls the count of found ones differs by 6 at most, of 2774 in `pages`.

macOS keeps its own reader and Core ML in the add-on. They are there on every Mac, and the text models would add 40 MB to the download.

`runs.csv` holds each count and `setup.json` the versions. [docs/vision.md](../../vision.md#how-well-it-works) says what each set is.

## What weakens this result

- All texts are English words and numbers. The models for other scripts are not measured.
- We tried the reader on single pictures of `pages`, `unseen` and `test` while we built it.
- Texts of one page repeat on the next one, so the texts are not independent, and we give no interval.
- `test` is the set that the drawing code makes now. Its numbers do not compare with those of model 0.1.0 in docs/vision.md.
- We give no time, because other work ran on this Mac.

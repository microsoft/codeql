---
category: minorAnalysis
---
* Path injection analysis now recognizes static helpers that return a canonical file only after checking that its parent equals the canonical allowed directory. Taint from the allowed directory is preserved.

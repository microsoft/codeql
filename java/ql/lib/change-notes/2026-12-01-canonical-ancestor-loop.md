---
category: minorAnalysis
---
* Path injection analysis now recognizes static helpers that return an unchanged canonical file after a canonical allowed directory is found by walking its parents. Recognition checks every input of the loop's SSA phi and preserves taint from the allowed directory.

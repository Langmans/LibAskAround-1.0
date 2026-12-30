# Changelog

## Unreleased

### MINOR 3

- `fallback` for `New`: what counts when the chosen addon is gone, such as nobody, instead of the first other one.
- `Get = false` in an adapter, for a table from another addon that has a `Get` of its own.
- A dropdown with a text for nobody but none for automatic shows it when the player chose nobody.

### MINOR 2

- The type of `Call` lets the editor take every value of an answer, without a warning. Nothing changes in the game.

### MINOR 1

- A list of adapters for other addons: the first with an answer counts, and one that breaks costs only its own.
- The player's choice of one, with a dropdown and a checkbox for AceConfig.

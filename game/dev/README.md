# The developer tool, and how an interface in this game is made

F1 or `/` opens the palette. Files: `tool.gd` (list of commands, search, open and closed), `parts.gd` (what the commands do; `SHOWN` has title, drawing and other words for each), `palette.gd` (what one sees), `dial.gd` (the slim line for one value), `corner.gd` (answers, FPS), `places/` (photographs, made again by `uv run play.py --devtest DIR --part places`), `test.gd`.

## A new command
One call in `parts.gd`: `act()`, `toggle()`, `number()`, `pick()` or `group()`. Then one line in `SHOWN`: a title in plain English, a drawing from `ICONS` in `palette.gd`, and the words somebody else would type for it. `--dev "..."` and the palette know it at once. Then `--devtest`.

## Rules for every interface here
The first F1 panel was a dark box at the side with small grey text, seven pages and lists of file names. The director banned it on 2026-12-26. It was made without looking at one good example. So, before any interface:

1. **Study first.** Look how two or three good programs solve the same problem, and at the approved places of this game: the list of players (Tab), the Esc menu. (Lightbown)
2. **What does the person want to do most?** That stands first, at most six things. The rest comes on request, never deeper than one more level. (Nielsen Norman Group)
3. **Every extra thing takes attention from the others.** Take away until it hurts. No text that only decorates. (Nielsen Norman Group)
4. **Show, do not list.** A photograph for a place, the Kirren sign for a word, a color for a color. No file names, no names of variables.
5. **Order by size, weight and room**, not by boxes and lines. One accent color (gold), only for what is chosen or on.
6. **Letters at least 18 pixels at 1080p**, titles from 20. Light letters on a calm ground. (Xbox Accessibility Guideline 101)
7. **One changes something while seeing it.** The interface steps aside: for the hour only a slim line stays at the bottom. Esc always brings back what was.
8. **Understand other words.** "teleport", "time" and "noclip" find the right thing. Show the short way beside it, so that one learns it. (Superhuman)
9. **It belongs to this world**: the colors of the land and the hour, the broken corners, Barlow. Never a black or grey translucent box.
10. **Look at it** by day, dusk, night and in the red land, as large as one plays, before showing it. Would it hold beside the list of players?

## Sources
- Nielsen Norman Group: [progressive disclosure](https://www.nngroup.com/articles/progressive-disclosure/), [complex applications](https://www.nngroup.com/articles/complex-application-design/), [aesthetic and minimalist design](https://www.nngroup.com/articles/aesthetic-minimalist-design/)
- Superhuman: [a remarkable command palette](https://blog.superhuman.com/how-to-build-a-remarkable-command-palette/). Retool: [designing the command palette](https://retool.com/blog/designing-the-command-palette)
- David Lightbown, Ubisoft: [tips for game tools](https://www.gamedeveloper.com/design/tips-for-building-game-dev-tools-and-ux-from-ubisoft-s-david-lightbown)
- Yacht Club Games: [debug features of Shovel Knight](https://www.yachtclubgames.com/blog/shovel-knight-debug-features)
- Microsoft: [Xbox Accessibility Guideline 101, text](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/101)

# The developer tool, and how an interface in this game is made

F1 or `/` opens the palette. Files: `tool.gd` (list of commands, search, open and closed), `parts.gd` (what the commands do; `SHOWN` has title, drawing and other words for each), `palette.gd` (what one sees), `dial.gd` (the slim line for one value), `corner.gd` (answers, FPS), `places/` (photographs, made again by `uv run play.py --devtest DIR --part places`), `test.gd`.

## Commands about players (`others.gd`)
As in Minecraft (director, 2026-12-28). **Only for those who make the game:** in the version players install, F1, `/` and `--dev` do nothing (director, 2026-12-28; `by_makers()` in `tool.gd`: is `play.py` there? Try it: `uv run play.py --as-player 1`). A player with that version can still be given things, moved or put out by a host who has the tool. The host can use the commands, whoever plays alone, and guests with `/op`. The palette offers players and things while one writes; Enter for the chat and then `/...` works too.

| Command | Does |
|---|---|
| `/give [NAME] SKILL` or `THING [how many]` | `/give Ilo tak mor`, `/give Ilo hammer stone 5`, `/give @a all`. `all`: every skill, `all things`: one of each. Without a name: to me |
| `/give [NAME] god shard [how many]` | as if absorbed; brings every skill, more room in the void and life. `/clear` does not take it back |
| `/op NAME`, `/deop NAME` | this guest may use give, clear, tp, kick, ban, unban, hour and fights, until they leave. The host does it for them |
| `/clear [NAME]` | takes given skills back |
| `/tp PLACE`, `/tp NAME`, `/tp x z`, `/tp x y z` | I go there |
| `/tp NAME me`, `/tp NAME PLACE`, `/tp NAME NAME` | they go there |
| `/kick NAME [why]` | out, they can come back |
| `/ban NAME [why]`, `/unban NAME` | out for good. It holds for the installed game of that player, not for the name; whoever deletes their saved game or changes the program gets round it |

`@a`, `everybody`: all. `@s`, `me`: myself. Other names for the same (`ALSO` in `tool.gd`): `teleport`, `go`, `time`, `store`, `pardon`. What concerns a guest goes to their computer as `ORDER` (`net/session.gd`).

## A new command
One call in `parts.gd`: `act()`, `toggle()`, `number()`, `pick()`, `group()` or `words()` (free text). Then one line in `SHOWN`: a title in plain English, a drawing from `ICONS` in `palette.gd`, and the words somebody else would type for it. `--dev "..."` and the palette know it at once. Then `--devtest`.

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

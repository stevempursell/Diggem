# Diggem

A voxel mining, survival and crafting game in the spirit of Space Engineers, Stationeers and modded Minecraft. You dig into a world made of blocks, pull out resources, and build machines, bases and vehicles out of them. Survival pressure (air, power, heat, hunger, whatever we settle on) is what makes the building matter.

The look we are aiming for is close to Risk of Rain 2: chunky readable shapes, strong silhouettes and bold colour, pushed a little further toward realism in materials and lighting. That balance is still open for discussion, so treat it as a direction rather than a rule.

This is a separate project from Gasp (F:\Dev\gasp-fable and the other gasp-* folders). Don't copy Gasp's design rules, art rules or docs in here unless Steve asks for them.

## Engine

Steve chose Godot 4 with Zylann's Voxel Tools (godot_voxel) on 2026-12-19, over Unreal and over building our own engine, because it gets us mining and building soonest.

- **Godot 4.7.2 stable**, the standard (non-.NET) build. Right now the exe sits in `C:\Users\Steve\Downloads\Godot_v4.7.2-stable_win64.exe\`; move it somewhere permanent and update this line.
- **Voxel Tools 1.7 as a GDExtension**, unzipped into `addons/zylann.voxel/`. This runs on the stock Godot build, so no custom engine build or export templates are needed. Its own release notes say it has had less testing than the module build, and FastNoise2 is not included (use Godot's FastNoiseLite or the voxel graph instead). If we hit a GDExtension-only bug, the fallback is Zylann's custom Godot 4.7.2 + Voxel Tools 1.7 build; never mix the two in one project.
- **GDScript** for game code. C# can only reach Voxel Tools classes through slow reflection calls, so it's a poor fit here. Write C++ GDExtension code only if profiling shows GDScript can't keep up.
- Docs: https://voxel-tools.readthedocs.io

## Where things stand

The repo holds only this setup. The Godot project (`project.godot`) and the Voxel Tools addon aren't in yet.

## This machine

- Windows 11, with PowerShell and Git Bash. The GPU is a GTX 1060 6GB, so prefer the Forward+ renderer with modest settings, keep SDFGI and volumetric fog optional, and keep the voxel view distance in check.
- Blender 5.3 in `C:\Program Files\Blender Foundation\Blender 5.3`.
- Aseprite in `C:\Program Files\Aseprite`.
- Node 26, .NET SDK, uv and Git LFS are on PATH. The GitHub CLI (`gh`) is not installed, and `python` is only the Microsoft Store stub, so run Python through `uv run`.

## MCP tools

Each one only answers when its app is running.

- **godot** (planned): Godot AI (github.com/hi-godot/godot-ai), an editor addon plus a small Python server run through uv. Install it from Godot's Asset Library tab, enable it under Project Settings > Plugins, then use its dock's Clients & Tools > Configure button to add the Claude Code entry. It needs Godot 4.7 or later. It sends usage stats by default, which can be turned off in its settings. A connected agent can run project code in the editor, so only use it on this project.
- **blender** (`.mcp.json`): the Blender MCP add-on, through `C:\Users\Steve\.local\bin\blender-mcp.exe`. Blender has to be running with the add-on connected. Use it for modelling props, tools, characters and block meshes, and for test renders.
- Claude.ai connectors (Notion, Google Drive, Docs, Sheets, Gmail, Calendar and others) follow Steve's account and work here without any project setup.
- The Unreal MCP is still set up for Steve's account in general but isn't used in this project. Pixel-art tools (PixelLab, OpenPixel, Aseprite) are set up for Gasp only.

## Working rules

- Ask Steve before every commit and every push. Branch off `main` for work; don't push to `main` without his word.
- Art, audio and addon binaries go through Git LFS (see `.gitattributes`). Never commit the `.godot/` folder.
- Make something playable early and judge it by what the player sees and does. Keep numbers in the technical notes, not in conversations about how the game should feel.
- Keep anything the design expects to vary (blocks, resources, recipes, machines) as data from the start, as Godot resources or data files, not hard-coded.

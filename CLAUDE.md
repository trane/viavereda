# Via Vereda Project Guidelines

## Project Structure

This project has **no root package.json**. All Node.js tooling lives in the `scripts/` directory.

```
viavereda/
├── scripts/              ← All Node.js work happens here
│   ├── package.json      ← The ONLY package.json
│   ├── CLAUDE.md         ← READ THIS when working on scripts
│   └── *.ts              ← TypeScript scripts
├── data/                 ← Generated data files
└── docs/                 ← Documentation
```

## Working with Scripts

**⚠️ IMPORTANT:** When working with anything in the `scripts/` directory, **read scripts/CLAUDE.md first**. It contains critical information about how to run TypeScript files correctly.

## Key Project Facts

- **Node.js v24.11.0** - Native TypeScript support (no tsx, ts-node, or flags needed)
- **No root package.json** - Don't create one, don't try to install root dependencies
- **scripts/package.json** - All Node.js dependencies and scripts live here
- **Type: module** - This project uses ESM (not CommonJS)

## Common Tasks

- Working on pipeline scripts → `cd scripts/` and read scripts/CLAUDE.md
- Running the full pipeline → `cd scripts && node run-pipeline.ts`
- Testing → `cd scripts && npm test`
- Type checking → `cd scripts && npm run typecheck`

## Before Installing Dependencies

**Always ask the user first.** This project has minimal dependencies by design.

---

## GitHub Copilot Integration

**For Copilot users:** This project includes a `.github/copilot-instructions.md` file that's automatically generated from all CLAUDE.md files in the repository.

- **When updating guidelines:** Edit the relevant CLAUDE.md file(s)
- **Automatic sync:** The pre-commit hook regenerates copilot-instructions.md
- **Manual regeneration:** Run `cd scripts && node build-copilot-instructions.ts`

---

## iOS Development Configuration

### xClaude Plugin Integration

This project is configured for the [xclaude-plugin](https://github.com/conorluddy/xclaude-plugin), which enables Claude to interact with Xcode, iOS Simulator, and build/test workflows.

**Configuration file:** `.mcp.json` (MCP server configuration)
- **Currently enabled:** `xc-ai-assist` (AI-powered development tools)
- **Token usage:** ~1200 tokens per session
- **Features:** Build automation, UI interaction, screenshot capture, accessibility tree

To switch MCP servers, edit `.mcp.json` and enable only ONE server at a time for optimal token efficiency. See comments in the file for available options.

### Xcode Project Structure

- **Workspace:** `viavereda.xcworkspace`
- **Project:** `ViaVeredaApp/ViaVeredaApp.xcodeproj`
- **Primary Scheme:** `ViaVeredaApp` (iOS app)
- **Secondary Scheme:** `ViaVeredaCore` (Swift package library)
- **Minimum iOS Version:** iOS 17.0

### Default Build Configuration

When building or testing with xclaude plugin tools:

- **Scheme:** `ViaVeredaApp`
- **Destination:** `platform=iOS Simulator,name=iPhone 15`
- **Configuration:** `Debug` (default)
- **SDK:** Auto-resolved from Xcode (iOS 18.0+)

### Testing

The project includes three test targets:
- `ViaVeredaAppTests` - App-level unit tests
- `ViaVeredaCoreTests` - Core library unit tests
- `ViaVeredaIntegrationTests` - Integration tests for ViaVeredaCore
- `ViaVeredaAppUITests` - UI tests for the app

### Working with iOS Simulator

**Preferred simulator:** iPhone 15 (iOS 18.0+)

When using xclaude plugin tools:
1. Build: Use scheme `ViaVeredaApp` with iPhone 15 simulator
2. Test: Same configuration as build
3. Launch: App bundle identifier is `com.casadosku.ViaVeredaApp`

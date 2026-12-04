# Compost (working title)

An active-to-idle incremental game: gather scraps, feed the heap, hatch strange creatures, and grow a backyard compost bin into a living ecosystem. Target: Steam.

- Design brief: [docs/DESIGN_BRIEF.md](docs/DESIGN_BRIEF.md)
- Decision log: [DECISIONS.md](DECISIONS.md)
- Roadmap: [docs/ROADMAP.md](docs/ROADMAP.md)

## Running it

Needs [Node.js](https://nodejs.org) 20+.

```
npm install      # once
npm run dev      # play at http://localhost:5173
npm test         # logic tests
npm run build    # typecheck + production build into dist/
```

Stack: TypeScript, Phaser 4, Vite, Vitest (see DECISIONS.md D11).

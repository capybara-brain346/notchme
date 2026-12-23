# Notchme landing page

Next.js (App Router), TypeScript, Tailwind CSS v4, shadcn/ui on Base UI, Motion and Lucide icons.

## Commands

Run from `web/`:

```bash
pnpm install
pnpm dev        # http://localhost:3000
pnpm lint
pnpm typecheck
pnpm build
```

## Layout

| Path | Purpose |
|---|---|
| `src/app/` | Routes, root layout, global styles and theme tokens |
| `src/components/ui/` | Components copied in by the shadcn CLI |
| `src/config/site.ts` | Site name, copy and links used in more than one place |

## Add a component

`components.json` registers Magic UI, Aceternity UI and React Bits. The CLI copies the source into `src/components/ui/`:

```bash
pnpm dlx shadcn@latest search @magicui -q marquee
pnpm dlx shadcn@latest add @magicui/marquee
```

Read the copied source before you commit it: these registries are third-party code.

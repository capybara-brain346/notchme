import { LogoMark } from "@/components/landing/logo";
import { siteConfig } from "@/config/site";
import { colors, copy, cues } from "../config";
import { pop, ramp, useBeat } from "../timing";
import { Headline } from "./headline";

export function EndCard() {
  const beat = useBeat();
  const logo = ramp(beat, cues.endCard, 0.8, pop);
  const link = ramp(beat, cues.finalHit, 1);

  return (
    <div style={{ position: "absolute", left: 120, top: 0, height: "100%", width: 800, display: "flex", flexDirection: "column", justifyContent: "center" }}>
      <div style={{ display: "flex", alignItems: "center", gap: 26 }}>
        <div style={{ scale: logo, width: 104, height: 104 }}>
          <LogoMark className="size-full" />
        </div>
        <Headline text={siteConfig.name} from={cues.endCard + 0.25} size={88} />
      </div>

      <Headline text={copy.tagline} from={cues.endCard + 0.75} size={94} style={{ marginTop: 44 }} />

      <div style={{ marginTop: 56, display: "flex", alignItems: "center", gap: 30, opacity: link, translate: `0 ${(1 - link) * 40}px` }}>
        <span style={{ padding: "20px 38px 22px", borderRadius: 24, background: colors.brand, color: "#ffffff", fontSize: 42, lineHeight: 1.1, fontWeight: 600, letterSpacing: "-0.02em" }}>
          {new URL(siteConfig.url).host}
        </span>
        <span style={{ fontSize: 30, lineHeight: 1.3, color: colors.muted, letterSpacing: "-0.01em" }}>{copy.footnote}</span>
      </div>
    </div>
  );
}

import { ImageResponse } from "next/og";
import { requests, sessions } from "@/config/demo";

export const alt = "The Notchme panel open under a MacBook notch, with a Claude Code permission request";
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

const { command, session } = requests.permission;
const { title, repo } = sessions[session];
const button = { display: "flex", borderRadius: 14, padding: "12px 24px", border: "2px solid #333333" };

export default function Image() {
  return new ImageResponse(
    <div
      style={{
        width: "100%",
        height: "100%",
        display: "flex",
        flexDirection: "column",
        alignItems: "center",
        color: "#ededed",
        background: "#dce8f9",
      }}
    >
      <div style={{ display: "flex", width: 420, height: 56, background: "#000000" }} />

      <div
        style={{
          display: "flex",
          flexDirection: "column",
          gap: 22,
          width: 800,
          padding: 36,
          borderRadius: 32,
          background: "#000000",
          fontSize: 26,
        }}
      >
        <div style={{ display: "flex", justifyContent: "space-between", fontSize: 28 }}>
          <div style={{ display: "flex", gap: 14 }}>
            <span>{title}</span>
            <span style={{ color: "#a1a1a1" }}>{repo}</span>
          </div>
          <span style={{ color: "#ffb224" }}>needs you</span>
        </div>
        <div style={{ display: "flex" }}>Run this command?</div>
        <div style={{ display: "flex", padding: 20, borderRadius: 16, border: "2px solid #262626" }}>{command}</div>
        <div style={{ display: "flex", justifyContent: "flex-end", gap: 14 }}>
          <div style={button}>Deny</div>
          <div style={button}>Always allow</div>
          <div style={{ ...button, background: "#ededed", borderColor: "#ededed", color: "#0a0a0a" }}>Allow</div>
        </div>
      </div>

      <div style={{ display: "flex", marginTop: 48, fontSize: 52, letterSpacing: -1.8, color: "#0d1017" }}>
        Answer Claude Code from your Mac notch.
      </div>
    </div>,
    size,
  );
}

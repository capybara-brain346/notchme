import path from "node:path";
import { Config } from "@remotion/cli/config";
import { enableTailwind } from "@remotion/tailwind-v4";

Config.setEntryPoint("video/index.ts");
Config.setPublicDir("video/public");
Config.setVideoImageFormat("jpeg");
Config.setJpegQuality(95);
Config.setCrf(16);
Config.setChromiumOpenGlRenderer("angle");
Config.setOverwriteOutput(true);

Config.overrideWebpackConfig((current) => {
  const config = enableTailwind(current);

  return {
    ...config,
    resolve: {
      ...config.resolve,
      alias: { ...config.resolve?.alias, "@": path.join(process.cwd(), "src") },
    },
  };
});

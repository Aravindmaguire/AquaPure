import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
export default defineConfig({
  plugins: [react()],
  build: {
    sourcemap: false,
    rolldownOptions: {
      output: {
        codeSplitting: {
          groups: [
            {
              name: "react",
              test: /node_modules[\\/](?:react|react-dom|scheduler)[\\/]/,
            },
            {
              name: "transport",
              test: /@firebase[\\/]webchannel-wrapper[\\/]/,
            },
            { name: "firestore", test: /@firebase[\\/]firestore[\\/]/ },
            { name: "firebase", test: /[\\/]@firebase[\\/]/ },
          ],
        },
      },
    },
  },
});

# ---- Stage 1: build (lint + babel). Dev dependencies live only in this stage. ----
FROM node:14-slim AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY babel.config.json .eslintrc.json ./
COPY src ./src
RUN npm run build

# ---- Stage 2: runtime image. Production dependencies and compiled code only. ----
FROM node:14-slim
ENV NODE_ENV=production
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --only=production && npm cache clean --force
COPY --from=build /app/dist ./dist
# multer writes temporary uploads here; uid 1000 (node) matches the host's ubuntu user
RUN mkdir -p /app/uploads && chown node:node /app/uploads
USER node
EXPOSE 5000
CMD ["node", "dist/index.js"]

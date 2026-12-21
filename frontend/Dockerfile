# ---- Stage 1: build the Angular app ----
FROM node:14-slim AS build
# These two values end up in the public JS bundle anyway, so build args are fine (not secrets).
ARG API_URL
ARG FACEBOOK_ID
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
# src/environments is gitignored, so generate it here.
RUN mkdir -p src/environments \
 && for f in environment.ts environment.prod.ts; do \
      printf "export const environment = {\n  production: true,\n  apiUrl: '%s',\n  facebookId: '%s'\n};\n" \
        "$API_URL" "$FACEBOOK_ID" > "src/environments/$f"; \
    done
RUN NODE_OPTIONS=--max-old-space-size=1536 npx ng build --prod

# ---- Stage 2: serve the static files with nginx ----
FROM nginx:1.27-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist/frontend /usr/share/nginx/html
EXPOSE 80

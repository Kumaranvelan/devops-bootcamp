FROM node:20-alpine3.19 AS deps
WORKDIR /app
COPY package.json package-lock.json* ./
RUN npm ci --only=production

FROM node:20-alpine3.19 AS runner
WORKDIR /app
RUN addgroup -S app && adduser -S app -G app
USER app
COPY --from=deps --chown=app:app /app/node_modules ./node_modules
COPY --chown=app:app . .
EXPOSE 3002
HEALTHCHECK --interval=30s --timeout=5s --retries=3 CMD wget -qO- http://localhost:3002/health || exit 1
CMD ["node", "src/index.js"]

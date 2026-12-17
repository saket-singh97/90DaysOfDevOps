# stage 1: install only the packages the app needs to run
FROM node:24-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

# stage 2: the app itself, on the same small base
FROM node:24-alpine
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY package.json server.js ./
# the node image already has a normal user called "node"
USER node
EXPOSE 3000
CMD ["node", "server.js"]

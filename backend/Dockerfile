FROM node:20-alpine

WORKDIR /app

# System deps for node-gyp/native modules and Alpine runtime
RUN apk add --no-cache bash python3 make g++ libc6-compat

# Enable Yarn (Berry) via Corepack
RUN corepack enable

# Copy full project so Yarn sees .yarnrc.yml and config
COPY . .

# Ensure scripts are executable and normalize line endings
RUN sed -i 's/\r$//' develop.sh || true && \
	sed -i 's/\r$//' docker-entrypoint.sh || true && \
	chmod +x develop.sh docker-entrypoint.sh

# Install dependencies (lockfile respected)
RUN yarn install

# Install Medusa CLI globally (match project version to avoid incompatibilities)
RUN npm install -g @medusajs/cli@2.8.4

# Ensure ts-node is available at runtime for loading TS config via medusa-config.js
RUN npm install -g ts-node@10.9.2

# Provide tsconfig-paths required by ts-node resolution in Medusa CLI
RUN npm install -g tsconfig-paths@4.2.0

# Build Medusa project
RUN yarn build

# Environment
EXPOSE 9000

# Use an entrypoint that writes .env files from runtime env and then calls develop.sh
ENV PGSSLMODE=disable
ENTRYPOINT ["/bin/bash", "./docker-entrypoint.sh"]

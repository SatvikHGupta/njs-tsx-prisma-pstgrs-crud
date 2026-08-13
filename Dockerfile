# Stage 1: Install production/build dependencies
FROM node:22-alpine AS deps

# Prisma ke liye OpenSSL install karta hai
RUN apk add --no-cache openssl

# Container ke andar working directory set karta hai
WORKDIR /app

# package files copy karta hai
COPY package.json package-lock.json ./

# Prisma schema copy karta hai taaki prisma generate/postinstall kaam kar sake
COPY prisma ./prisma

# package-lock ke according dependencies install karta hai
RUN npm ci --legacy-peer-deps


# Stage 2: Build Next.js application
FROM node:22-alpine AS builder

# Prisma ke liye OpenSSL install karta hai
RUN apk add --no-cache openssl

# Container ke andar working directory set karta hai
WORKDIR /app

# Dependencies deps stage se copy karta hai
COPY --from=deps /app/node_modules ./node_modules

# Application ka source code copy karta hai
COPY . .

# Next.js telemetry disable karta hai
ENV NEXT_TELEMETRY_DISABLED=1

# Prisma Client generate karta hai
RUN npx prisma generate

# Next.js production build create karta hai
RUN npm run build


# Stage 3: Production runtime
FROM node:22-alpine AS runner

# Prisma runtime ke liye OpenSSL install karta hai
RUN apk add --no-cache openssl

# Container ke andar working directory set karta hai
WORKDIR /app

# Production environment set karta hai
ENV NODE_ENV=production

# Next.js telemetry disable karta hai
ENV NEXT_TELEMETRY_DISABLED=1

# Non-root group create karta hai
RUN addgroup -g 1001 -S nodejs

# Non-root user create karta hai
RUN adduser -u 1001 -S nextjs -G nodejs

# Next.js standalone server aur required dependencies copy karta hai
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./

# Next.js ki static CSS/JS files copy karta hai
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

# Public assets copy karta hai
COPY --from=builder --chown=nextjs:nodejs /app/public ./public

# Prisma schema aur migrations copy karta hai
COPY --from=builder --chown=nextjs:nodejs /app/prisma ./prisma

# Generated Prisma engine/client files copy karta hai
COPY --from=builder --chown=nextjs:nodejs /app/node_modules/.prisma ./node_modules/.prisma

# Prisma Client package copy karta hai
COPY --from=builder --chown=nextjs:nodejs /app/node_modules/@prisma ./node_modules/@prisma

# Prisma CLI package copy karta hai
COPY --from=builder --chown=nextjs:nodejs /app/node_modules/prisma ./node_modules/prisma

# Prisma CLI executable copy karta hai
COPY --from=builder --chown=nextjs:nodejs /app/node_modules/.bin ./node_modules/.bin

# Seed script ke liye tsx package copy karta hai
COPY --from=builder --chown=nextjs:nodejs /app/node_modules/tsx ./node_modules/tsx

# Application ko non-root user se run karta hai
USER nextjs

# Container port 3000 expose karta hai
EXPOSE 3000

# Next.js standalone production server start karta hai
CMD ["node", "server.js"]

#!/usr/bin/env sh
set -e

echo ======================== Info
echo "Running from user: $(whoami)"
echo "Running from path: $(pwd)"
echo "Node version: $(node -v)"
echo "NPM version: $(npm -v)"
echo ========================

# Scaffold NestJS once
if [ ! -f "$(pwd)/package.json" ]; then
  npx --yes @nestjs/cli new . --package-manager npm --skip-git
fi

# Install dependencies
if [ -f package-lock.json ]; then
  npm ci
else
  npm install
fi

echo ======================== Run API

if [ "$APPSETTING_DEV" = "true" ]; then
  npm run start:dev
else
  npm run build
  npm run start:prod
fi

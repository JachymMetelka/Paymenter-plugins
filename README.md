# Paymenter-plugins

Custom plugins and extensions for [Paymenter](https://paymenter.org/).

## Environment Setup

This repository includes a repo-scoped `.agents/environment.json` that ensures `openssh-client`, `rsync`, and `sshpass` are installed for deploying plugins over SSH/SFTP, alongside PHP 8.3 and Composer.

## Deploying Plugins to Your Paymenter Server

1. Copy `.env.example` to `.env` (gitignored) and fill in your server details, or configure the same variables as environment secrets:
   - `PAYMENTER_SSH_HOST`
   - `PAYMENTER_SSH_PORT` (default: `22`)
   - `PAYMENTER_SSH_USER`
   - `PAYMENTER_SSH_PASSWORD`
   - `PAYMENTER_REMOTE_PATH` (e.g., `/var/www/paymenter/extensions`)
   - `PAYMENTER_LOCAL_PATH` (default: `./extensions`)

2. Run the deployment script (automatically runs `php -l` syntax checks before uploading):

```bash
# Preview changes with rsync
./scripts/deploy.sh --dry-run

# Upload via rsync over SSH (default)
./scripts/deploy.sh

# Or upload via SFTP
./scripts/deploy.sh --method sftp
```

## Keeping a Local Copy on Your Computer

Clone this repository locally and pull updates whenever changes are saved to GitHub:

```bash
git clone https://github.com/JachymMetelka/Paymenter-plugins.git
cd Paymenter-plugins
git pull
```
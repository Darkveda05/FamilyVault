# FamilyVault

FamilyVault is a private, self-hosted vault for your family's important records: family
members, documents, a phonebook, medical and health, property, finances, emergency information,
education, estate, important dates and more. Everything stays on your own server. Documents are
encrypted, every user signs in with their own account (two-factor authentication supported),
and backups are encrypted.

## Install

You need a Linux server with Docker (Compose v2), and a domain served over HTTPS.

```bash
curl -fsSLO https://raw.githubusercontent.com/Darkveda05/FamilyVault/main/install.sh
sudo bash install.sh --url https://vault.example.com
```

The installer downloads the latest FamilyVault release from the FamilyVault update server,
checks its signature, installs it in `/opt/familyvault-app`, asks for the owner account and
starts FamilyVault on `127.0.0.1:7070`. Point your HTTPS proxy or tunnel (for example
Cloudflare Tunnel or Caddy) at `http://127.0.0.1:7070`, then open your domain and sign in.
If you were given a registration code, add `--code` and the code.

## Update

Open **Administration → Software updates** and click **Install update**: a backup is taken
first, a progress bar shows how far it has got, and a failed update is rolled back.

## Uninstall

```bash
sudo /opt/familyvault-app/scripts/uninstall.sh            # removes the container; your data is kept
sudo /opt/familyvault-app/scripts/uninstall.sh --purge    # also deletes all data, keys and backups
```

## License

Copyright (c) 2026 Darkveda05. All rights reserved. See [LICENSE](LICENSE).

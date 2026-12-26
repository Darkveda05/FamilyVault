# FamilyVault

FamilyVault is a private, self-hosted vault for your family's important records: family
members, documents, a phonebook, medical and health, property, finances, emergency information,
education, estate, important dates and more. Everything stays on your own server. Documents are
encrypted, every user signs in with their own account (two-factor authentication supported),
and backups are encrypted.

## Preview

![The family dashboard with a calendar and events, a meal planner, reminders, tasks, a shopping list, photos and notes](screenshots/dashboard.jpg)

Medical & Health, Documents, the family tree and the Phonebook:

<p align="center">
  <img src="screenshots/medical.jpg" width="400" alt="Medical &amp; Health: a list of records with the person, the date and the next check">
  <img src="screenshots/documents.jpg" width="400" alt="Documents: a list of encrypted files with their expiry dates">
  <img src="screenshots/family-tree.jpg" width="400" alt="The family tree with grandparents, parents and children">
  <img src="screenshots/phonebook.jpg" width="400" alt="The Phonebook: favourite and emergency contacts with call buttons">
</p>

On a phone, in light and dark:

<p align="center">
  <img src="screenshots/phone-dashboard.jpg" width="240" alt="The dashboard on a phone">
  <img src="screenshots/phone-menu.jpg" width="240" alt="The menu with all modules on a phone">
  <img src="screenshots/phone-dark.jpg" width="240" alt="The Phonebook on a phone in the dark theme">
</p>

Photos and ringing alerts:

<p align="center">
  <img src="screenshots/phone-photos.jpg" width="240" alt="A car's record on a phone: four photos and the buttons Take a photo and Choose photos">
  <img src="screenshots/phone-photo-large.jpg" width="240" alt="One of these photos, opened large">
  <img src="screenshots/phone-alert.jpg" width="240" alt="An alert on a phone: Swimming lesson, with its day and time and the buttons Open and Stop">
</p>

Most records can hold photos, taken with the camera or chosen from the device. Events, reminders
and tasks can alert you at their time: FamilyVault rings while it is open and sends a notification
while it is closed.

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

## Open it from your own computer (SSH tunnel)

FamilyVault listens only on the server itself, so port 7070 cannot be reached from outside. With an
SSH tunnel you can still open it in the browser on your own computer, for example before your
domain works.

1. On your own computer, open a terminal (on Windows: PowerShell) and run this command. Replace
   `user` with your login name on the server and `SERVER_IP` with the server's IP address.

   ```bash
   ssh -L 7070:127.0.0.1:7070 user@SERVER_IP
   ```

2. Keep that window open. Closing it closes the tunnel.
3. Open `http://127.0.0.1:7070` in Chrome, Edge or Firefox and sign in as usual.

- This works with the installer's default settings. Nothing has to be changed on the server.
- Safari may not let you sign in this way: the sign-in cookies are marked as secure, and Safari
  may accept those over HTTPS only. Use another browser, or open your HTTPS address.
- If port 7070 is already in use on your own computer, change only the first number:
  `ssh -L 8080:127.0.0.1:7070 user@SERVER_IP`, then open `http://127.0.0.1:8080`.
- On a phone, open your HTTPS address instead.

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

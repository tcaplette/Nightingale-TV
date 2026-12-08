# Nightingale TV server

Runs [Nightingale TV](https://github.com/tcaplette/Nightingale-TV)'s channels on an always-on machine (a NAS, a home server) and serves them to Plex, Jellyfin, Emby or any IPTV app as a network tuner, with a guide, commercial breaks and channel logos, the same as on the TV.

## Install

The server runs on 64-bit Intel/AMD (x86-64) and 64-bit ARM (arm64/aarch64) machines, which covers most current NAS boxes. To check yours, run `uname -m` on it: `x86_64` or `aarch64` means it's supported. 32-bit ARM (`armv7l`) isn't supported. Docker picks the right image by itself, so the steps are the same on both.

1. Save [`docker-compose.yml`](docker-compose.yml) in a folder on the server, and set `PUID`, `PGID` (run `id` to see yours) and `TZ` in it.
2. Start it:
   ```
   docker compose up -d
   ```
3. Open the setup link from the log:
   ```
   docker compose logs | grep "to set up"
   ```
   Make the first admin account (a user name and a password), then either **Restore a backup** from the Nightingale TV app (Menu → Backup & restore → **Save to a file**, or **Use your phone or computer** → **Download backup**) or **Start fresh**, and sign in to your Jellyfin, Emby or Plex server.

Everything else is set up in the web admin at `http://<server>:8484`, from a computer or a phone: profiles, channels and their icons, programming blocks, channel groups, commercials, Live TV sources, export, backups and users. It works with no internet connection. The **Live TV export** page lists each lineup's tuner address, M3U and XMLTV URLs.

## Add the tuner

- **Plex:** Live TV & DVR → Set up Plex DVR → enter the tuner address from the web admin (`http://<server>:5004`).
- **Jellyfin / Emby:** Live TV → Tuner devices → add HD Homerun with that address, then add the XMLTV URL as the guide.
- **IPTV apps:** use the M3U and XMLTV URLs.

## Watching in the browser

The web admin's **Watch** page lists every channel of the profile, and the **Guide** has **Watch** on each channel and on the program on now. Channels play in the page (Chrome, Edge, Firefox, Safari, iPhone and iPad) with pause, skip, **Restart**, **Live**, captions and a channel strip, and no internet. The browser gets the channel's export stream remuxed as HLS, so it shares the stream with Plex and Jellyfin: one encode per channel, counted once in the **stream limit**. Going back in time starts a stream of that viewer's own, which counts too; when the limit is full the player stays live and says so. Each channel playing in a browser keeps about 60 MB of 2-second segments in `/config/cache/com.coffeehauslabs.nightingale_tv/hls/`, deleted when it stops and when the server starts. YouTube channels keep YouTube's own player, which needs the browser to reach youtube.com.

### On demand

The web admin's **On Demand** page plays a profile's shows and movies in the browser from any point, each viewer in a stream of their own (counted in the stream limit), and reports where they stopped to the media server under the profile's **Update watch status**. **Play on Live TV** queues a show or movie on the profile's **On Demand** export channel (999, or the first free number above it), which Plex, Jellyfin and IPTV apps tune like any other channel. Its queue and the position reached are kept per profile in `/config`.

## Settings

| Variable | Default | |
|---|---|---|
| `PUID`, `PGID` | 1000 | user and group that own `/config` |
| `TZ` | UTC | time zone for the schedule and guide |
| `NTV_SETUP_PORT` | 8484 | web admin port |
| `NTV_LAN_HOST` | | address shown in the web admin's URLs (set it on a bridge network) |
| `NTV_RESET_PASSWORD` | | `1` for one start when an admin's password is forgotten (see below) |
| `NTV_WEB_DIR` | the image's `web/` | where the web admin is served from (only for trying one you built) |
| `NTV_ERROR_REPORTS` | | `0` turns off [error reports](../README.md#error-reports) to the developer |

## YouTube

YouTube runs on the server with your own Google client only (type **TVs and Limited Input devices**, steps at [coffeehauslabs.com/projects/nightingale-tv/youtube-client](https://coffeehauslabs.com/projects/nightingale-tv/youtube-client)): web admin → the profile's Servers → Add a server → **YouTube** → Client ID and Client secret (or **Upload JSON file**) → the code at google.com/device → your channels. There's no channel limit. YouTube allows its videos only in its own player, so YouTube channels aren't in the M3U or HDHomeRun lineups (Plex, Jellyfin, Emby, IPTV players): watch them on the web admin's **Watch** page, which needs the browser to reach youtube.com. The token and client secret are kept encrypted in `/config`, never in backups or the log. A restored TV backup keeps its YouTube channels; **Sign in again** asks for your own client.

## SMB shares and converting for TVs

A profile can use **SMB shares** (a NAS, a Windows or Samba shared folder) as well as, or instead of, a media server: web admin → the profile's Servers → Add a server → SMB share. On a bridge network the server finds no hosts on its own (Docker's bridge passes no multicast); type the share's address, such as `smb://192.168.1.5/media`. Share passwords are kept encrypted in `/config` with a key file only the app's user can read, never in backups or the log. The image's FFmpeg reads the shares' files for their lengths and converts them for export.

**Convert for other TVs** (web admin → Servers, admins) lets Android TVs that can't play a share's file, or can't convert it fast enough, have this server convert it. Turn it on and enter the 6-digit code it shows on the TV (Servers → Convert on other Nightingale TVs). It needs the same share in one of its profiles, converts only files in that share's mapped folders, and counts its conversions with export's streams. It listens on port 8487; with host networking TVs find it over SSDP, on a bridge network they type `http://<NTV_LAN_HOST>:8487`.

Everything is kept in `/config`: the household in `/config/com.coffeehauslabs.nightingale_tv/`, with the user accounts in `nightingale.db` there, and caches in `/config/cache/`. Ports: 8484 (web admin), 5004 and up (one per exported profile), 8487 (Convert for other TVs, when on).

**Networking:** `docker-compose.yml` uses host networking. If that clashes with other ports on the machine, use [`docker-compose.bridge.yml`](docker-compose.bridge.yml) and set `NTV_LAN_HOST` to the server's address.

## Users

Each person signs in to the web admin with their own account:

- **Admins** can do everything: users, profiles, export, backups and restore.
- **Users** see and edit only the profiles an admin assigns them (Users → Edit). A kid profile's settings ask a user for a grown-up profile's PIN, and a profile with a PIN asks for it once per session, as on the TV. Admins aren't asked.

Anyone can change their own password (Change password). Five wrong passwords in a minute from one address, or for one name, lock sign-in for a minute.

**Forgotten admin password:** add `NTV_RESET_PASSWORD: "1"` to the compose file and restart. Every session ends and a new setup link is logged; open it, pick the admin account and set its new password. Other accounts and their passwords stay as they are. Remove the variable again afterwards.

The **Backups** page shows when the server last backed up, and offers **Download a backup**, **Restore from a file** and, after a restore, a lineup reset or a removed profile, **Undo** with **Restore** and **Download**. The server keeps one automatic backup and one undo point, not a list: for history, back up `/config` with the volume. Backups made here hold the account names, roles and profiles, never passwords. Restored on a new server, each account that isn't there yet is added and shows **Needs a password** until an admin sets one; the admin who restored stays an admin. The TV app ignores the accounts.

## Account

The server can join the household's [Account](../README.md#account), so profiles, channels and settings made in the web admin show up on the household's TVs, and the reverse. It uses your own Supabase only, set up as [SELF_HOSTING.md](../SELF_HOSTING.md#account-on-your-own-supabase) describes. That needs no email service: the server signs in with an email and password, and no email is sent.

The first time an admin signs in to a new server's web admin, it offers Account: the **Your own Supabase** screen, with **Continue** and **Skip** (users who aren't admins never see it, and after **Skip** no admin sees it again). Later it's under web admin (admins only) → **Account**. Enter the **Project address** and the **Publishable key** (never the secret key) and choose **Continue**. Then sign in with the email and password your TVs use (**Create account** if this is the household's first device; a forgotten password is reset in the Supabase dashboard). If the server already has profiles, choose **Use the household from your account** or **Replace it with this server's setup**; an undo point is saved first either way (**Backups** → **Undo**). The page then shows the last sync, **Sync now**, **Devices**, **Backend**, **Sign out** and **Delete account data**.

**What stays on the server:** its accounts and their passwords, which profiles each user is assigned, Live TV export, and every server and share sign-in. A profile that arrives from a TV asks to sign in to its servers once in the web admin. The account sign-in is kept in `/config`, outside backups. The server stays connected to the backend while it runs, so it needs internet access to sync; everything else keeps working without it.

## Updating

```
docker compose pull && docker compose up -d
```

## Making a new image (maintainers)

1. Set `NTV_VERSION` in the [`Dockerfile`](Dockerfile) to the new version (for example `1.2.0`), so a local `docker build` gets the same one.
2. Publish the release with tag `v1.2.0` (pushing the tag, or creating the release on GitHub with a new tag). The "Linux release" workflow builds the Linux app natively for both architectures and attaches `nightingale-tv-linux-x64-1.2.0.tar.gz` and `nightingale-tv-linux-arm64-1.2.0.tar.gz`, each with its `.sha256`. It then builds this folder's image for `linux/amd64` and `linux/arm64`, each on a machine of its own architecture, and smoke-tests each one there ([`smoke_test.sh`](smoke_test.sh): healthy with an empty `/config`, web admin on 8484, the right architecture, a clean `docker stop`). Only when both pass does it publish one multi-arch image as `ghcr.io/tcaplette/nightingale-tv-server:1.2.0` and `:latest`. If either build or smoke test fails, no tag is written and `:latest` stays on the previous release.

**Pre-release tags** (`v<x.y.z>-rc<n>`, for example `v1.2.10-rc1`) build and publish the same way, but the GitHub release is marked pre-release (even if it was created by hand without the box ticked) and the image gets only `:1.2.10-rc1`, never `:latest`. Use one to check a release end to end before users get it.

A local `docker build` uses the release file for the machine's own architecture; `docker buildx build --platform linux/arm64 .` builds the other (it only downloads the arm64 file, so it needs no emulation until the final stage). Other architectures stop with a message naming the supported ones.

To build the image for a release that already exists: Actions → Linux release → Run workflow, with its tag (`v1.1.0`).

**Rolling back:** Actions → Linux release → Run workflow, with "Use workflow from" set to the previous release's tag and that tag as the input. Its own workflow and Dockerfile then run and republish its `:<version>` and `:latest`. Don't run it from `main` for a release older than multi-arch support: the new workflow's arm64 build would check out that tag's x64-only build script and fail.

The first time, make the package public: GitHub → your profile → Packages → nightingale-tv-server → Package settings → Change visibility → Public.

## Testing a new image (maintainers)

Before publishing, run the server idle check against the image ([`tool/idle_budget/`](../tool/idle_budget/README.md)):

```
tool/idle_budget/server_check.sh --docker <image>
```

It starts the container with a prepared config signed in to a test server, sends `HEAD` to a channel every 5 s for a minute, plays one viewer for 10 s, then measures 5 minutes idle. It fails if a probe starts a stream, if a stream ffmpeg is still running 20 s after the viewer left, if the app and its virtual display use 1% of a core or more, or if anything is left running after the container stops.

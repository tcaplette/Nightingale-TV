# Google sign-in: production and verification

A checklist for moving Nightingale TV's Google Cloud project from **Testing** to **In production**, and through Google's verification of the YouTube scope. Do the steps in order, in the [Google Cloud Console](https://console.cloud.google.com/), signed in with the Google account that owns the project.

Why: while the project is in Testing, Google refuses every account that isn't on the test-user list ("Access blocked: Nightingale TV has not completed the Google verification process"), and signs testers out every 7 days.

What the app asks for (from `lib/server/youtube/google_sign_in.dart`):

| | |
|---|---|
| OAuth client type | **TVs and Limited Input devices** (the device flow: a code entered at google.com/device) |
| Scopes | `openid` and `https://www.googleapis.com/auth/youtube.readonly`, nothing else |
| Scope class | `youtube.readonly` is *sensitive*, not *restricted*: verification is a brand and scope review, with no security assessment |

The client's ID and secret live in the git-ignored `assets/youtube/client/nightingale-tv-youtube.json` (`lib/server/youtube/youtube_client_config.dart`). None of the steps below change it.

## 1. Domain

1. Open [Google Search Console](https://search.google.com/search-console) with the project owner's account.
2. Add the property `coffeehauslabs.com` as a **Domain** property and verify it with the DNS TXT record Google gives (at the domain's DNS host).
3. In the Cloud Console, go to **Google Auth Platform → Branding → Authorized domains** and add `coffeehauslabs.com`.

## 2. Branding

**Google Auth Platform → Branding:**

| Field | Value |
|---|---|
| App name | `Nightingale TV` |
| User support email | `support@coffeehauslabs.com` |
| App logo | `icons/nightingale-tv-logo-120.png` (120 × 120 PNG, in this repository) |
| Application home page | `https://coffeehauslabs.com/projects/nightingale-tv` |
| Application privacy policy link | `https://coffeehauslabs.com/projects/nightingale-tv/privacy` |
| Application terms of service link | `https://coffeehauslabs.com/projects/nightingale-tv/terms` |
| Authorized domains | `coffeehauslabs.com` |
| Developer contact information | the project owner's email |

Before saving, open each of the three links in a private browser window and check that it loads. Google's reviewers check that the home page names the app, links the privacy policy, and describes what the app does with YouTube.

## 3. Data access

**Google Auth Platform → Data access → Add or remove scopes.** The list must hold exactly:

- `openid`
- `.../auth/youtube.readonly`

Remove anything else. When Google asks how the app uses the sensitive scope, paste this text word for word:

> Nightingale TV reads the signed-in user's own YouTube subscriptions so they can pick channels to watch as TV channels in the app's program guide, and reads those channels' public video details to schedule them. It never writes to the account. Data stays on the user's device.

## 4. Publish

**Google Auth Platform → Audience → Publish app**, then confirm. The publishing status becomes **In production**.

From this moment:

- every Google account can sign in, with no test-user list;
- sign-ins no longer end after 7 days;
- until verification is done, users see Google's "Google hasn't verified this app" page. They continue with **Advanced → Go to Nightingale TV**;
- the project can take at most 100 new users until it is verified.

Do step 5 in the same session, so the 100-user cap doesn't last longer than it has to. Users past the cap can still sign in with **Use my own Google client** on the YouTube code step.

## 5. Verification

**Google Auth Platform → Verification Center → Prepare for verification**, check every page, then **Submit for verification**.

Google asks for a demo video. Record it as below, upload it to YouTube as **Unlisted**, and paste its link into the form.

### Demo video script

Record the TV (or the Linux app in a window) and a computer browser, in one take if you can, with no cuts during the sign-in.

1. On the TV, open Menu → Servers → **Add a server** → **YouTube**. Hold on the step for a few seconds: the consent sentence, the three QR codes (YouTube Terms of Service, the Nightingale TV terms of service, the privacy policy), and the code.
2. On the computer, open a browser at `https://www.google.com/device` with the **address bar visible**, and type the code from the TV.
3. Pick the Google account. Google's consent page shows **Nightingale TV** and the access it asks for ("See your YouTube account"). Hold on it so the app name, the scope and the address bar are all readable.
4. Choose **Allow** (tick the YouTube box if Google shows one).
5. Back on the TV, the subscription picker lists the account's subscriptions. Tick a few and choose **Done**.
6. Open the guide, go to one of the new YouTube channels and let a video play for a few seconds.

Say or caption what each step is: Google's reviewers watch for the app name on the consent page, the exact scope, and the YouTube data being used as the scope text says.

### Answers to Google's usual follow-up emails

- **Why `youtube.readonly` and not a narrower scope?** The YouTube Data API has no narrower scope that reads a user's subscriptions. `subscriptions.list` with `mine=true` needs `youtube.readonly` (or a broader one). The app only reads: it never calls an insert, update or delete method.
- **Where is the data stored?** Only on the user's own device (TV, phone, Linux PC or the user's own server). Nightingale TV has no server that receives YouTube data. Each item is refreshed or deleted within 30 days. Sign-in tokens are stored encrypted on the device. Removing YouTube, signing out or deleting the profile revokes the token with Google and deletes the data.
- **Is the data shared or sold?** No. It's used only to show the user their own channels. The privacy policy's Limited Use statement says so.
- **Which API methods are called?** `subscriptions.list` (mine), `channels.list`, `playlistItems.list` and `videos.list`, for the subscribed channels' public videos.
- **Where can the reviewer see the privacy policy and terms in the app?** On the YouTube sign-in step (QR codes and, on phones and Linux, links), and on Menu → Licences (the about page).

Reply from the project owner's account. Google often takes a few days to weeks, and may ask for a changed video or text: change only what they ask for.

## 6. After approval

1. Sign in with a Google account that was never a test user, on a TV with a fresh install: the "Google hasn't verified this app" page no longer appears.
2. In `README.md` → **YouTube channels**, delete the paragraph that starts **"Google hasn't verified this app"** (its first sentence: "Until Google finishes reviewing Nightingale TV, Google shows a warning page…"). The verified app has no warning to explain.
3. Nothing in the app changes: **Use my own Google client** on the code step stays, for users who prefer their own client or hit YouTube's daily limit.

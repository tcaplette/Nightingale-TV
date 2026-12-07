# Bug fixes, November 29 – December 5, 2026

The bugs fixed in Nightingale TV this week, as people saw them, and what changed.

## Crash or freeze with several servers

**Reported by:** a user whose app crashed or stopped responding once more than 2 or 3 servers were added, with error reports from two TVs:
- a HiSmartTV A4 (1.8 GB, Android 9), which closed unexpectedly right after Menu → Servers → Add a server;
- a Xiaomi Mi TV (1 GB, Android 9), which ran out of memory three times and closed unexpectedly 11 times, each time about a minute after a library scan.

**What happened:** every library scan, including the one that starts when a server is added, scanned every server again. While it did, the app kept each server's scan in memory and also wrote each one out on the app's main thread, and the whole library too. All of that came on top of the library already in use. On a TV with 1 or 2 GB of memory, the peak in the middle of a scan grew with every server added. Somewhere around the third to fifth server it was more than the TV could spare: the app first slowed down as it struggled for memory, and then Android closed it.

**Fix:**
- Adding a server now scans only that server. Its programs join the other servers' as they were last scanned, and the other servers are scanned again at the next library refresh. Adding a fifth server costs one server's scan, not five.
- Each server's scan is saved as soon as it's built, off the main thread, and isn't kept in memory.
- Putting every server's programs together happens off the main thread too, reading one server's saved scan at a time. The rules for which copy plays and what each channel airs are the same.
- Saved libraries are read a programme at a time, at launch too, instead of all at once.
- Library refreshes that run on a timer, or for a profile that isn't on screen, now wait while Android says memory is short. A refresh you ask for, and the scan of a server you just added, still run at once.
- On the test setup, with seven servers of about 10,000 programs each, a scan now needs 20–35% less memory on top of the library in use.
- Error reports now say how many servers of each kind a profile has and how many programs its library holds (numbers only, never a name or an address), so a report like this one can be traced at once.

## The library stopped refreshing after a server was removed

**Found through:** the checks with several servers, while fixing the crash above.

**What happened:** after removing the last added server from a profile, if any of its folders were still in a commercial pool or a custom channel, every library refresh failed. The main server was asked about the removed server's folders, which it doesn't have, and the removed server's programs stayed on the channels.

**Fix:**
- A server's scan only ever asks about its own folders.
- A removed server's folders show as "Not found on the server" in the pool and channel editors, ready to be taken out.
- A refresh asked for while one was already under way, after a server was added or removed, now runs again with the profile's servers as they are.

## No picture when one of two servers was down (Android)

**Found through:** the same checks, on an Android TV emulator.

**What happened:** with the same program on two servers, if the first one in **Play from** was switched off, Android TVs sometimes showed an error instead of playing the program from the other server. This happened when the app had already asked that server how to play the program earlier in the session.

**Fix:** the program now plays from the next server that has it, at the scheduled position, as it already did when the server failed at any other point.

## Error messages running off the screen

**Found through:** the same checks.

**What happened:** when a channel couldn't play because a server didn't answer, the message on the TV could include the server's whole request address, and ran off the bottom of the screen.

**Fix:** the message shows at most six lines.

## YouTube blocked by Google

**Reported by:** a user who chose Add a server → YouTube and got Google's "Access blocked: Nightingale TV has not completed the Google verification process" page, with no way to add YouTube.

**What happened:** Nightingale TV's Google project was still in Google's testing stage, where Google lets in only the accounts on a short tester list, and signs even those out every 7 days. Every other account was refused on Google's own page. Using your own Google client gets around it, but that option was only under Menu → Servers → YouTube → Google client, which needs a YouTube server first, so a blocked user could never reach it. The README also described the wrong warning (it said to choose **Continue**).

**What to do now:**
- On the YouTube code step, choose **Use my own Google client** (it's under the code). Enter your own client's Client ID and Client secret, or open the file Google downloads on a phone or computer, then enter the new code. The steps are on that screen and at coffeehauslabs.com/projects/nightingale-tv/youtube-client. Your YouTube channels then have no 5-channel limit.
- The Docker server and its web admin always use your own Google client, as before, so they weren't affected.

**Fix:**
- **Use my own Google client** is on the first YouTube step. Back returns to a new code from Nightingale TV's client.
- Nightingale TV's Google project is being moved to production and submitted for Google's verification. Once it's in production, any Google account can sign in with Nightingale TV's client, and sign-ins no longer end after 7 days. Until Google finishes its review, Google shows "Google hasn't verified this app": choose **Advanced**, then **Go to Nightingale TV**. Once Google verifies the app, that warning goes away too.
- The sign-in step and the about page now link the new Nightingale TV terms of service (coffeehauslabs.com/projects/nightingale-tv/terms) beside YouTube's terms and the privacy policy. The privacy policy gives the right channel limit (5, not 10) and Google's Limited Use statement.
- The README describes the warning as Google shows it now.

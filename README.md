# Word'It: setup and user guide

Word'It is a FlutterFlow word game: two pictures make one word, such as SUN + FLOWER = SUNFLOWER. Players build the answer from 10 letter tiles, with hints and shuffles to help. It has 3 stages of 17 levels, a daily puzzle with streaks, daily quests, a weekly race with friends, a Coin Store, a daily prize wheel and 12 achievements. Players start as guests and can save their progress with an email code. Reward videos (AdMob), dark mode, music and sound effects are included. Every rule runs on the server (Supabase): the app can't change coins, progress or answers.

The setup files are in the GitHub repository linked as **Documentation** on the Marketplace listing. It holds everything the game needs besides the FlutterFlow project you bought:

| File | What it is |
|---|---|
| `README.md` | This guide: setup steps, keys, how to play, how the game is secured |
| `WordIt_Setup_Guide.pdf` | This guide as a PDF, with every setup file as an appendix |
| `CONTENT.md` | Every level and answer, and the source and licence of every picture |
| `sql/1_schema.sql` | The whole database: 31 tables (17 of them private), 4 views, 26 game functions and 36 helpers, row-level security on every table, a rate limit on every player action, and the storage bucket for the pictures |
| `sql/2_levels.sql` | The 3 stages, 51 levels and 6 daily puzzles, with their pictures, credits and answers |
| `sql/3_economy.sql` | Rewards and prices: the Coin Store, the prize wheel, achievements, daily quests, reward videos and the weekly race |
| `sql/4_verify_install.sql` | Read-only check that confirms the installation is complete |
| `sql/5_security_tests.sql` | 44 automated security and game-rule tests; changes nothing |
| `storage/game-images.zip` | The 108 pictures for the storage bucket (5 MB) |
| `supabase/functions/game/index.ts` | Edge Function: runs every game action on the server |
| `supabase/functions/purchases/index.ts` | Optional Edge Function: the RevenueCat webhook, for selling coin packs later |
| `supabase/functions/admob-ssv/index.ts` | Optional Edge Function: Google's server-side check of reward videos |
| `supabase/templates/` | The two emails that send players their sign-in code |
| `supabase/config.toml` | Settings for deploying the Edge Functions with the Supabase CLI |
| `tests/` and `.github/workflows/security-tests.yml` | Install the database and run the tests automatically on every push (GitHub Actions) |
| `CHECKSUMS.txt` | SHA-256 fingerprints to confirm your files are complete and unchanged |

**Time needed:** about 40 minutes, plus AdMob when you publish. **Cost:** nothing to start; the Supabase and Brevo free plans are enough. **Experience needed:** none; every click is listed below.

Every SQL file runs in a single transaction and checks its input first. If something is wrong, it stops with a plain-English message and changes nothing, so you can fix the cause and run it again. Files 1 to 3 can also be run again later, for example after you change a price: players keep their progress and coins.

---

## Part A: Setup

### What you need

- A FlutterFlow account with the Word'It project in it (you get it on purchase).
- A free Supabase account: sign up at https://supabase.com.
- An email (SMTP) service, to send the 6-digit codes that save a player's progress, for example Brevo (free up to 300 emails a day: https://www.brevo.com). Supabase's built-in email only reaches the members of your own Supabase organization, at 2 emails an hour. You can skip it at first: everything except saving progress to an email works without it.
- Optional: a Google AdMob account (https://admob.google.com), to earn from ads. Until you add yours, the game shows Google's test ads (Step 7).
- Optional: the Supabase CLI (https://supabase.com/docs/guides/cli), to deploy the Edge Functions from a terminal. The dashboard's editor works too.
- The setup files: open the **Documentation** link on the Marketplace listing (the GitHub repository), click the green **Code** button, then **Download ZIP**, and unzip it on your computer.

### Keys and settings at a glance

| Value | Where you find it | Where it goes |
|---|---|---|
| Project URL | Supabase > Project Settings > Data API | `sql/2_levels.sql` (Step 2), FlutterFlow (Step 6) |
| anon public key | Supabase > Project Settings > API Keys > Legacy API keys | FlutterFlow > Settings & Integrations > Supabase |
| SMTP login and key | Brevo > SMTP & API > SMTP | Supabase > Authentication > Emails > SMTP Settings |
| `REVENUECAT_WEBHOOK_SECRET` | Optional. A random value you make, 24 characters or more | Supabase > Edge Functions > Secrets, and RevenueCat |
| AdMob App IDs | AdMob > Apps > App settings | FlutterFlow > Settings & Integrations > AdMob |
| AdMob rewarded ad unit IDs | AdMob > Apps > Ad units | FlutterFlow > App Values > Constants |

Never put the **service_role** key, your database password or the SMTP key into FlutterFlow. The Edge Functions receive the service_role key from Supabase automatically, on the server.

### Step 1: Create your Supabase project

1. Sign in at https://supabase.com and click **New project**.
2. Enter a name, choose a strong database password (save it somewhere safe) and pick the region closest to your players.
3. Click **Create new project** and wait about two minutes until it is ready.
4. Open **Project Settings > Data API** and copy the **Project URL** into a note. It looks like `https://abcdefghijklmnopqrst.supabase.co`. The 20 letters and digits after `https://` are your **project ref**; below, `<ref>` means your project ref.
5. Open **Project Settings > API Keys**, then the **Legacy API keys** tab, and copy the **anon public** key. You need it in Step 6.

### Step 2: Install the database

1. In Supabase, open **SQL Editor** in the left menu and click **New query**.
2. Open `sql/1_schema.sql` in any text editor (Notepad, TextEdit, VS Code), select everything, copy it, paste it into the SQL Editor and click **Run**. It takes a few seconds and finishes with "Success. No rows returned".
   Supabase may first warn that the query has a destructive operation, because the file replaces its own views, functions and security policies when you run it again. Click **Run this query**: it never deletes players or progress.
3. Open `sql/2_levels.sql`. In the **EDIT HERE** line near the top, replace `https://YOUR-PROJECT-REF.supabase.co` with your Project URL from Step 1, keeping the quotes:

   ```sql
   project_url text := 'https://abcdefghijklmnopqrst.supabase.co';
   ```

   Click **New query**, paste the edited file and click **Run**. It adds the 3 stages, the 51 levels and the 6 daily puzzles. The game loads its pictures from your project, at the address made from this URL.
4. Click **New query**, paste `sql/3_economy.sql` and click **Run**. It sets the rewards and prices; to change them later, see "Customising".

Run the files in this order. Each one checks that the one before it has run, and stops with a message if not.

### Step 3: Upload the pictures

1. Unzip `storage/game-images.zip`. You get five folders: `cards`, `covers`, `food`, `nature` and `sports`, with 108 pictures in all.
2. In Supabase, open **Storage**. The bucket **game-images** is already there: Step 2 created it, public, with a 1 MB limit per file and WebP pictures only. Open it.
3. Drag the five folders into the bucket together. Keep the folder names: the pictures must end up at paths such as `nature/p001/a.webp`.
4. Check one picture in your browser: `https://<ref>.supabase.co/storage/v1/object/public/game-images/covers/nature.webp`. You should see a forest.

In Step 8, `4_verify_install.sql` confirms that all 108 pictures are in place, and names any that are missing.

### Step 4: Set up sign-in

Every player starts as a guest, so nobody has to sign up to play. A 6-digit email code saves a guest's progress to an email address, and signs in to that progress on another phone.

1. In Supabase, open **Authentication > Sign In / Providers**:
   - Turn on **Allow anonymous sign-ins**.
   - Open **Email**, check that it is enabled, and set **Email OTP Length** to `6` and **Email OTP Expiration** to `600` seconds. The length must match the app constant `otpLength` (Step 6.6). Click **Save**.
2. Open **Authentication > Emails > SMTP Settings**, turn on **Enable custom SMTP** and enter your email service. With Brevo:
   1. In Brevo, open **Senders, Domains & Dedicated IPs** and add the address the codes will come from. For reliable delivery, also add and authenticate your domain there: Brevo lists the DNS records to add. Brevo can't authenticate free addresses such as gmail.com; with one, it sends from a brevosend.com address and puts yours in Reply-To, where every player can see it.
   2. Open **SMTP & API > SMTP**, choose **Generate a new SMTP key**, copy the key, and note the **Login** shown on that page.
   3. In Supabase, enter:

      | Field | Value |
      |---|---|
      | Sender email | Your sender address, for example `noreply@yourdomain.com` |
      | Sender name | `Word'It` |
      | Host | `smtp-relay.brevo.com` |
      | Port | `587` |
      | Username | The **Login** from Brevo's SMTP page |
      | Password | The SMTP key (not an API key) |

3. Open **Authentication > Emails > Templates** and change two templates. The app asks for a code, so both must contain `{{ .Token }}`; the default templates send a link, which the app can't use.
   - **Magic Link** (signs in to saved progress). Subject: `{{ .Token }} is your Word'It sign-in code`. Body: the contents of `supabase/templates/magic_link.html`.
   - **Change Email Address** (saves a guest's progress to an email). Subject: `{{ .Token }} is your Word'It code to save your progress`. Body: the contents of `supabase/templates/email_change.html`.

   Click **Save** after each one.
4. Open **Authentication > Rate Limits** and check the values. By default, one IP address can start 30 guest sessions an hour, and in 5 minutes make 30 sign-in requests, check 30 codes and refresh sessions 150 times; players on one network, such as a school's Wi-Fi, share these. A player waits 60 seconds before asking for another code, and your project sends 30 code emails an hour once custom SMTP is on. Raise the email limit if many players save their progress at once, within your email plan. The game's own actions have separate limits for each player (see "Rate limits" under "Security and privacy").
5. Open **Authentication > Attack Protection** and leave CAPTCHA **off**. The app sends no CAPTCHA token, so with CAPTCHA on, guest sign-ins fail and the game can't start.
6. Optional: Google or Apple sign-in is off and untested. To try it, turn on the provider in Supabase, and add `com.capstoneers.wordit://login-callback` (with your own package name) under **Authentication > URL Configuration > Redirect URLs**. Then, in FlutterFlow, change `mobileRedirect` in the custom action `accountSocial` to the same address, set up the matching deep link, and turn on the constant `enableGoogleSignIn` or `enableAppleSignIn`.

### Step 5: Deploy the Edge Functions

**`game` (required).** The app sends every game action to this one function: starting a session, guesses, hints, shuffles, Coin Store buys, quests, reward videos, friends, the weekly race, the welcome-back gift, the daily spin, achievements and **Delete account**. It checks the player's session, then runs the matching database function with server rights, so coins, progress and answers never depend on what the app sends. Deploy it one of two ways:

- **From the dashboard:** open **Edge Functions**, click **Deploy a new function > Via Editor**, name it `game`, replace the sample code with the contents of `supabase/functions/game/index.ts`, and click **Deploy function**.
- **With the Supabase CLI**, from the folder you unzipped: run `supabase login`, then `supabase functions deploy game --project-ref <ref>`. The included `supabase/config.toml` applies the right settings.

Leave the function's JWT verification on. If every game action then fails with `401 Invalid JWT`, which can happen on projects that use Supabase's new JWT signing keys, turn verification off in the function's settings (with the CLI, deploy with `--no-verify-jwt`). Both are safe: the function itself refuses any call without a valid player session.

The function needs no secrets of its own: Supabase gives every function `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` on the server.

**`purchases` (optional, for selling coin packs later).** The RevenueCat webhook: it credits coins once per store transaction and takes them back after a refund. The app doesn't sell coin packs yet (see "Limitations").

1. Deploy `supabase/functions/purchases/index.ts` as `purchases`, with JWT verification **off**: RevenueCat sends no Supabase token. With the CLI: `supabase functions deploy purchases --project-ref <ref>`.
2. Open **Edge Functions > Secrets** and add `REVENUECAT_WEBHOOK_SECRET`, a random value of 24 characters or more.
3. In RevenueCat, open **Integrations > Webhooks**. Enter the URL `https://<ref>.supabase.co/functions/v1/purchases` and the same secret as the authorization header value.

Until the secret is set, the function answers `503` and credits nothing.

**`admob-ssv` (optional, for AdMob's server-side verification).** Google calls this function after each reward video watched to the end; it checks Google's signature and records the reward. You need it only to turn on server-side verification (Step 7).

1. Deploy `supabase/functions/admob-ssv/index.ts` as `admob-ssv`, with JWT verification **off**: Google sends no Supabase token. With the CLI: `supabase functions deploy admob-ssv --project-ref <ref>`.
2. It needs no secrets: it reads Google's public keys itself, and answers `403` to any call with a wrong signature. Its URL is `https://<ref>.supabase.co/functions/v1/admob-ssv`.

### Step 6: Connect FlutterFlow to your Supabase project

1. In FlutterFlow, open **Settings & Integrations > Integrations > Supabase**. Paste the **Project URL** as the API URL and the **anon public** key from Step 1, then click **Get Schema**.
2. Open **API Calls**, select the group **WordItGame**, and set its **API Base URL** to `https://<ref>.supabase.co/functions/v1/`.
3. Open the **StageSelection** page. Each of its three stage cards has a container named `Container-Image`. Change each one's image URL to your bucket:
   - `https://<ref>.supabase.co/storage/v1/object/public/game-images/cards/nature.webp`
   - the same address with `cards/sports.webp`
   - the same address with `cards/food.webp`
4. Open the **GameScreen** page and set the default value of its page state `coverUrl` to `https://<ref>.supabase.co/storage/v1/object/public/game-images/covers/nature.webp`. It shows for a moment while a level loads.
5. Open **Settings & Integrations > App Details** and change the package name `com.capstoneers.wordit` to your own.
6. Check the app constants under **App Values > Constants**:

   | Constant | Default | What it controls |
   |---|---|---|
   | `enableQuests` | `true` | The Daily Quests button in the game toolbar |
   | `enableShop` | `true` | The Store button in the game menu, and the "Get more in the Store" tips |
   | `enableGoogleSignIn` | `false` | The Google button on the Account page (Step 4.6) |
   | `enableAppleSignIn` | `false` | The Apple button on the Account page (Step 4.6) |
   | `otpLength` | `6` | The number of boxes for the email code. It must match Supabase's Email OTP Length (Step 4.1) |
   | `enableNotifications` | `false` | The Notifications button in Settings. There is no notification feature behind it yet, so keep it off |
   | `enableAds` | `true` | All ads (Step 7). With `false`, the game shows no ads |
   | `rewardedAdUnitAndroid` | Google's test ID | The Android ad unit for the reward videos |
   | `rewardedAdUnitIos` | Google's test ID | The iOS ad unit for the reward videos |
   | `interstitialEveryLevels` | `0` | The ad between levels: how many solved levels come between two of them, for example `3`. `0` turns that ad off and keeps the reward videos |
   | `enableRemoveAds` | `false` | The Remove Ads offer in the Store. Keep it off: the app has no purchase flow yet |
   | `enableVip` | `false` | The VIP offer in the Store. Keep it off for the same reason |

### Step 7: Set up ads (AdMob)

The game shows ads on Android and iOS only, never on the web or in FlutterFlow's Run Mode: there, the buttons show the usual "out of hints" tips. The project comes with Google's test IDs, so it shows test ads until you enter your own.

**Reward videos.** Each has its own daily limit in `sql/3_economy.sql`:

- **A free hint or shuffle:** when a player runs out, the Hint or Shuffle button offers a short video; after the whole video, the `game` function adds 1 hint or 1 shuffle and the app uses it at once. 5 a day (`ad_reward_daily_cap`). The Shuffle offer shows only when at least two letters can still move.
- **Double the coins** on the Level Completed sheet: 3 a day, within 2 hours of the solve (`ad_double_daily_cap`, `ad_double_window_minutes`).
- **Reveal a word**, such as SUN of SUNFLOWER, from the hint offer or the game menu: 3 a day (`ad_word_daily_cap`).
- **Skip a level** from the game menu: 1 a day, never the daily puzzle (`ad_skip_daily_cap`).
- **+20 coins** in the Coin Store: 3 a day (`ad_store_coins`, `ad_store_daily_cap`).
- On the Events tab: the **daily gift** of 1 hint and 1 shuffle, **double a collected quest reward**, and the **streak saver**, which keeps a streak broken by one missed day, once in 7 days (`streak_save_days`).
- **An extra spin** of the prize wheel: 1 a day (`spin_video_cap`).

**An ad between levels** (interstitial) is off by default. Set `interstitialEveryLevels` to `3`, for example, and **Next level** shows a full-screen ad after every 3 solved levels, then opens the next level.

The music and sounds pause while an ad plays. Videos load ahead of time, so one usually starts at once; while one is still loading, a "Getting your video ready…" card shows for up to 12 seconds.

To try the ads on an Android phone, download an APK from FlutterFlow after your last change is saved and install it on the phone. Each change needs a new APK.

#### Connect your AdMob account

1. **Add the apps.** In AdMob, open **Apps > Add app** and add the Android app and the iOS app separately. You can add an app before it is in a store.
2. **Enter the App IDs.** Each app has an App ID like `ca-app-pub-1234567890123456~1234567890`, under **App settings** in AdMob. In FlutterFlow, open **Settings & Integrations > AdMob** and enter them as the Android and iOS app keys.
3. **Create the ad units.** In each app, open **Ad units > Add ad unit** and create a **Rewarded** unit. If you turn on the ad between levels, also create an **Interstitial** unit. The reward amount you set in AdMob doesn't matter: the `game` function decides every reward.
4. **Enter the ad unit IDs**, which look like `ca-app-pub-1234567890123456/1234567890`:
   - Reward videos: the constants `rewardedAdUnitAndroid` and `rewardedAdUnitIos`, under **App Values > Constants**.
   - Ad between levels, if you use it: open the **GameScreen** page and its action block `submitGuess`. In the branch for a solved level, open the **Load Interstitial Ad** action and replace the two test IDs; this action takes typed IDs only, not constants.

#### Test safely

- Never tap your own live ads: AdMob can limit or close an account for invalid clicks.
- **Show Test Ads** in FlutterFlow's AdMob settings affects only FlutterFlow's own ad actions, here the ad between levels. The reward videos always use the IDs in the two constants. So keep Google's test IDs in those constants, and **Show Test Ads** on, until you build for the stores.
- To try your own ad units on your phone, first make it a test device: find its advertising ID under **Settings > Google > Ads** (on some phones **Settings > Privacy > Ads**), then in AdMob open **Settings > Test devices > Add test device**. On a test device, your own ad units show test ads marked "Test mode", which earn nothing and are safe to tap. Emulators and simulators count as test devices without any setup.

Google's test IDs, from Google's test ads pages for Android (https://developers.google.com/admob/android/test-ads) and iOS (https://developers.google.com/admob/ios/test-ads), and the sample App IDs from Google's "Get started" guides:

| | Android | iOS |
|---|---|---|
| App ID | `ca-app-pub-3940256099942544~3347511713` | `ca-app-pub-3940256099942544~1458002511` |
| Rewarded | `ca-app-pub-3940256099942544/5224354917` | `ca-app-pub-3940256099942544/1712485313` |
| Interstitial | `ca-app-pub-3940256099942544/1033173712` | `ca-app-pub-3940256099942544/4411468910` |

#### Before you publish

1. Turn off **Show Test Ads**, and check that the two constants hold your own IDs (and the Load Interstitial Ad action too, if you use it).
2. **Consent:** Google requires a consent message for players in the EEA, the UK and Switzerland. In AdMob, open **Privacy & messaging** and create a European regulations message for both apps. In FlutterFlow, turn on **Show GDPR Consent Dialog at App Launch** in the AdMob settings; it is off in this project.
3. **iOS tracking:** without App Tracking Transparency (ATT) permission, iOS players still see ads, but not personalised ones, which usually earn less. To ask for permission, also create an IDFA explainer message in **Privacy & messaging**, and add an `NSUserTrackingUsageDescription` text as a custom permission under **Settings & Integrations > Permissions** in FlutterFlow.
4. **Children:** if your players include children, turn on the **Child-Directed Settings**, set **Ad Content Filtering** to G, and follow each store's rules for children's apps. The project uses PG.
5. **app-ads.txt:** put an `app-ads.txt` file on the website listed on your store pages; AdMob shows the line to add on its **app-ads.txt** page.
6. **Store forms:** in Google Play Console (**App content**) say that the app contains ads, and include the data the ads SDK collects in **Data safety**; in App Store Connect, include it in **App Privacy**. Google lists that data for Google Play (https://developers.google.com/admob/android/privacy/play-data-disclosure) and the App Store (https://developers.google.com/admob/ios/privacy/data-disclosure).
7. **Few ads at first:** AdMob reviews a new app once it is linked to its store listing (**App settings** in AdMob). Until then, it may show few or no live ads.

#### Server-side verification (optional)

The `game` function adds every reward itself, pays each request once, and keeps every daily limit, even when several claims arrive at once. But unless you turn on server-side verification (SSV), it trusts the app's word that a video was watched, so a modified app could claim the daily video rewards without watching. With SSV, Google's servers report each video watched to the end, and the game pays a video reward only after that report has arrived. It works only with your own rewarded ad units.

1. Deploy the `admob-ssv` function (Step 5).
2. In AdMob, open **Apps**, your Android app, **Ad units**, then its rewarded ad unit. In the advanced settings, edit **Server-side verification** and choose **Set up and verify callback URL**.
3. Enter `https://<ref>.supabase.co/functions/v1/admob-ssv`, choose **Verify URL**, then **Use verified URL**. Leave the User ID and Custom data test fields empty: the app sends both itself.
4. Do the same for the iOS app's rewarded ad unit.
5. With your own ad unit IDs in the two constants, watch one reward video to the end on a test device. Within a few seconds, the table `private.ssv_rewards` in Supabase (**Table Editor**, schema `private`) has a row with the player's id. If no row appears, check the callback URL and leave SSV off.
6. In `sql/3_economy.sql`, set `ssv_required = true`, then run the file again.

With SSV on, a player who asks for the reward before Google's report arrives sees "Your reward is on its way" and taps again a moment later, without another video. If Google's reports ever stop arriving, for example after you change ad units, every video reward waits: set `ssv_required = false` and run `3_economy.sql` again.

#### Turn ads off

Set `enableAds` to `false`: the game shows no ads, and the Hint and Shuffle buttons show the usual tips. Leave the AdMob integration on in FlutterFlow even then, because the custom action `showRewardedAd` and the AdMob actions on GameScreen need its package. To remove AdMob completely, first delete the custom action `showRewardedAd` and its call in the GameScreen action block `watchAd`, and the AdMob actions in `submitGuess` and in the **Next level** action of the Level Completed sheet; then turn off the integration.

### Step 8: Check the installation

1. In the SQL Editor, paste `sql/4_verify_install.sql` into a new query and click **Run**. You see 15 rows:
   - rows 1 to 13 should say **PASS**. Row 13 says **TODO** until all the pictures are uploaded (Step 3), and names some that are missing;
   - rows 14 and 15 are **INFO**: they only report settings and numbers.
   - A **FAIL** in rows 1 to 8 means `1_schema.sql` did not finish: run it again. In rows 9 to 11, run `2_levels.sql` again with your Project URL; in row 12, run `3_economy.sql` again.
2. Paste `sql/5_security_tests.sql` into a new query and click **Run**. It creates three test players inside a block that is rolled back, so it changes nothing, and shows 44 rows: every row should say **PASS**. If Supabase warns about a destructive operation (the test deletes its own test player to check account deletion), click **Run this query**.
3. Play a test round. In FlutterFlow, click **Test** or **Run**, then tap **Play**. The game signs in a guest by itself and opens the stages.
   - Choose a stage and solve its first level (the answers are in `CONTENT.md`). A new player starts with 100 coins, 2 hints and 2 shuffles.
   - Open **Settings > Account > Save my progress**, enter your email, then the 6-digit code you receive. In Supabase, **Authentication > Users** now lists the player with your email.
   - Open **Events > Achievements**: **First word** shows **Collect**. Collect it, and your coins go up by 10.
   - Open **Events > Daily Spin** and spin the wheel. On the **Store** tab, buy the **Daily deal**: it then shows **Bought** until the next day.
   - On a phone (a test build or FlutterFlow's Local Run, because Run Mode has no ads): use up your hints, tap **Hint**, choose **Watch video** and watch the test video to the end. A letter is revealed.

If the game says it could not start, check Step 4.1 (anonymous sign-ins), Step 4.5 (CAPTCHA off), Step 5 (the `game` function) and Steps 6.1 and 6.2 (the addresses).

The game is ready.

---

## Part B: Using the app

The bottom tab bar has five tabs: **Levels**, **Events**, **Friends**, **Ranks** and **Store**. **Settings** is on the home screen and in the game menu.

### Home and the first game

The home screen shows the logo and **Play**. Every player starts as a guest: progress is saved on the server from the first level, and can be saved to an email at any time (see "Account"). The first level opens with **How to Play**, which explains the game with that level's own pictures; it is also on the About page.

### Levels

**Levels** shows the stages, Nature, Sports and Food, as cards with each one's progress. **Select** opens a stage's 17 levels: solved levels show as done, the next one is open, and the rest unlock in order. A stage card also shows when it is complete.

### The board

1. Two pictures make one word: say each picture's name and join them (SUN + FLOWER = SUNFLOWER).
2. Tap the letter tiles to fill the answer slots in order; tap a filled slot to send its letter back.
3. When every slot is full, the server checks the word. A wrong guess shakes the answer and costs nothing.
4. **Hint** reveals one right letter, skipping the letters already placed right; it costs 1 hint. **Shuffle** mixes the letters not yet placed; it costs 1 shuffle. Each asks first, unless the player turned that off (**Settings > Confirm Hints**, **Confirm Shuffles**).
5. Out of hints or shuffles, the game offers a reward video (on phones) or points to the Store.
6. The game menu offers **Settings**, **Reveal word** and **Skip level** (each after a video, on phones) and **Stages**.

A solved level opens **Level Completed**: the word, how it reads, a short fact, and the reward: 10 coins, 5 more without a hint, and race points. **Next level**, **Replay** and **Stages** continue from there. Solving the last level of a stage also pays the stage reward: 50 coins, 1 hint and 1 shuffle. A board in progress is kept on the phone, so a player can leave and come back to it.

### Events

**Events** collects the daily goals:

- **Daily puzzle:** one new puzzle a day for everyone, worth 25 coins, plus 5 more for each day of a streak after the first, up to 25 more. The **streak saver** video keeps a streak broken by one missed day, once a week.
- **Daily quests:** Daily Champion (solve today's daily puzzle, 25 coins), Word Explorer (solve 3 new levels today, 30 coins) and Sharp Eye (solve a new level without a hint, 20 coins). **Claim** pays the coins, and **Double** doubles them after a video.
- **Daily gift:** 1 hint and 1 shuffle for one video a day.
- Tiles open the **Weekly Race**, **Friends**, the **Daily Spin** and **Achievements**, each showing what is waiting.

The daily puzzle, the quests and the daily limits turn over at midnight UTC (`daily_timezone` in `3_economy.sql`).

### Friends

Every player has a name (such as "Player 1234"), one of 12 cartoon avatars and an 8-character friend code. On **Friends**, players change their name and avatar, copy or share their code, and add a friend by code. The other player accepts or declines the invite; two players who invite each other become friends at once. Friends can be marked as favourites or removed. A badge on the tab counts the invites waiting.

### Ranks

The weekly race starts every Monday. A level solved for the first time scores 10 points, 5 more without a hint, and today's daily puzzle scores 20; replays and skipped levels score nothing. **Ranks** shows the world's top 50, with the player's own rank, and the player among their friends.

### Store

The **Store** sells hints and shuffles for coins: packs of 3 and 10, three bundles, and a **Daily deal** that can be bought once a day. Cards show how much a pack saves. A video gives 20 free coins, up to 3 times a day. Coins come from levels, stages, the daily puzzle, quests, achievements, the prize wheel and the welcome-back gift. The coin packs for money show "coming soon" (see "Limitations").

### Daily Spin

One free spin of the prize wheel a day, and one more after a video. The server draws the prize (coins, hints or shuffles) before the wheel turns. The Store shows a banner while the free spin is ready.

### Achievements

12 lifetime goals, such as First word, Sharp eye and Lucky spinner, worth 10 to 100 coins each. Each pays once, when the player taps **Collect**.

### Welcome back

A player who returns after 2 days away gets a gift of 1 hint, 1 shuffle and 30 coins; after 7 days away, 3 hints, 3 shuffles and 100 coins. It shows on the Levels tab and pays once per absence.

### Settings and Account

- **Settings:** Music, Sound Effects, Dark Mode, Haptics, Confirm Hints and Confirm Shuffles, and the **About** page with the picture credits.
- **Account:** a guest's progress lives on the server, tied to that phone. **Save my progress** links it to an email with a 6-digit code, so it can be restored on any phone with **I already have an account**. Signing in that way replaces the guest progress on that phone with the saved progress. **Sign out** and **Delete account** are here too. Deleting an account removes the player's progress, coins, friends and race points, and can't be undone.

---

## Security and privacy

Word'It is built so that the database and the `game` Edge Function, not the app, enforce every rule.

- **The app can only read.** Row-level security is on for every table, every view reads with the signed-in player's permissions, and no table accepts a write from the app. Every change goes through the `game` function, which checks the player's session first.
- **The answers stay on the server.** They are in the `private` schema, with the coin ledger and the friends lists, and the app can't reach that schema. The server checks every guess and decides every reward.
- **Each player sees only their own data:** their wallet, progress, quests and rewards. Signed-out visitors can read only the game's catalog (stages, levels, pictures and prices), never a player's data or an answer.
- **Rewards are paid once.** Every action carries a request id, and a repeated request (for example after a lost connection) gets the first reply back and pays nothing more. Prices come from the server, never from the app, and coins never go below 0. Daily limits hold even when several claims arrive at once.
- **No account ids are shown.** Friends lists and race boards show names, avatars and points; players find each other by friend code.
- **Deleting an account deletes all of the player's game data:** progress, wallet, quests, friendships and race points.
- **No secret keys in the app.** The app holds only the public anon key. The service_role key stays in Supabase, on the server.
- **Reward videos** can be checked by Google's servers before they pay (Step 7, "Server-side verification").
- **Rate limits.** Every player action has a limit for each player, so a script or a modified app can't flood the game with requests (see below).
- **Automated tests.** `sql/5_security_tests.sql` checks 44 rules on your own Supabase project (Step 8.2), the rate limits among them. On every push to this repository, GitHub Actions (`.github/workflows/security-tests.yml`, using `tests/run.mjs`) installs the database in Postgres, checks the install files, and runs the same tests. To run them on your computer, install Node.js 24 (the version the tests run on), then in the `tests` folder run `npm install` and `npm test`.

### Rate limits

The database counts each player's calls of each action, in `private.rate_limits` and `private.rate_counters`. A player over a limit gets the answer HTTP 429, with a `Retry-After` header that says how many seconds to wait, and nothing is stored. The app shows its usual "try again" message, and the action works again once the time is up. Normal play stays well below these limits:

| Actions | Default limit for each player |
|---|---|
| Opening screens: `start_session`, `daily_status`, `ad_status`, `social_status`, `leaderboard`, `achievements` | 60 a minute each |
| Playing and rewards: `submit_guess`, `use_hint`, `use_shuffle`, `ad_reward`, `spin`, `claim_achievement` | 30 a minute each |
| Answering, removing and starring friends: `answer_invite`, `remove_friend`, `favorite_friend` | 30 a minute each |
| Coin Store buys and quests: `buy_item`, `claim_quest` | 20 a minute each |
| The welcome-back gift: `claim_comeback` | 10 a minute |
| Friend invites: `add_friend` | 20 an hour |
| Name and avatar: `set_profile` | 10 in 10 minutes |

**Delete account** has no limit, because it can succeed only once. The RevenueCat and AdMob webhooks have none either: they accept only calls from those services (Step 5). Sign-in has Supabase's own limits, for each IP address (Step 4.4). To change a limit, see "Customising".

---

## Customising

- **Rewards and prices:** edit `sql/3_economy.sql` and run it again; players keep their progress and coins. The defaults: 100 welcome coins, 10 per level (5 more without a hint), 50 per stage, 25 for the daily puzzle plus a streak bonus, 5 free videos a day, the Coin Store prices, the 8 wheel prizes, the 12 achievements and the 3 daily quests.
- **Store prices:** the pack and bundle cards are built in the **CoinStore** page, with their prices typed in. If you change a price in `3_economy.sql`, change it on its card too: the price text and the `price` in its buy action. Otherwise the server refuses the buy with "… now costs N coins". The Daily deal's card reads its price from the server. A new item in `store_items` also needs a new card.
- **Rate limits:** run SQL like `update private.rate_limits set max_calls = 60, per_seconds = 60 where action = 'submit_guess';` in the SQL Editor. It applies at once, and running `1_schema.sql` again keeps your values. An action without a row gets 60 calls a minute.
- **Colours, fonts and the app's name, icon and splash screen:** FlutterFlow's Theme Settings and Settings & Integrations. Every screen uses the theme.

### Add a level

A new level needs only data, no app changes. Each needs two square pictures (640 × 640 px, WebP, under 1 MB) whose names joined make the answer, and 10 letters that contain the answer's letters.

1. Upload the two pictures to the bucket, in a new folder named after the level's id, such as `nature/p052/a.webp` and `nature/p052/b.webp`.
2. Run SQL like this in the SQL Editor, with your own values. Stage levels use the ids `p052` to `p099`, and the daily pool `p107` and up; `level_number` is the next number in the stage.

   ```sql
   begin;
   insert into public.puzzles (id, stage_id, level_number, answer_length, tile_ids, tile_letters) values
     ('p052', 'nature', 18, 8,
      array['t01','t02','t03','t04','t05','t06','t07','t08','t09','t10'],
      array['L','S','E','R','H','A','S','E','T','L']);
   insert into public.puzzle_clues (puzzle_id, clue_order, image_path, alt_text, credit_name, credit_url, license) values
     ('p052', 1, 'nature/p052/a.webp', 'Blue sea under a clear sky', 'Photographer name', 'https://www.pexels.com/photo/...', 'Pexels License'),
     ('p052', 2, 'nature/p052/b.webp', 'A spiral shell on the sand', 'Photographer name', 'https://www.pexels.com/photo/...', 'Pexels License');
   insert into private.puzzle_solutions (puzzle_id, answer, clue_reading, explanation) values
     ('p052', 'SEASHELL', 'SEA + SHELL', 'A seashell is the hard home a sea animal leaves behind.');
   commit;
   ```

3. Run `sql/4_verify_install.sql`: row 10 checks that every level can be solved with its letters, and row 13 that its pictures are uploaded.

The `explanation` is the fact shown on Level Completed. Players who finished the stage find the new level open next time.

To change a level that players are playing, also add 1 to its `revision` in `public.puzzles`: hints already revealed on it are then cleared, so they can't point to the old answer.

**A new stage** needs app changes as well as data: a fourth card on the StageSelection page, the custom functions `cardStageId`, `stageTargetAt` and `stageDoneAt`, and the LevelSelection page's header.

**The answers are public in this repository** (in `CONTENT.md` and `sql/2_levels.sql`). That's fine for trying the game, but before you launch your own, change some levels or add new ones, and keep your own level files private.

---

## Limitations

- **Coin packs** in the Coin Store show "coming soon". The server side is ready (the `coin_packs` table, the `purchases` webhook and `game_credit_purchase`), but the app has no RevenueCat purchase flow. To add one, the app must log in to RevenueCat with the Supabase user id.
- **Remove Ads and VIP** are ready on the server, sold through RevenueCat like the coin packs, but off in the app (`enableRemoveAds`, `enableVip`) for the same reason.
- **Notifications:** the Settings button is hidden (`enableNotifications`), and there are no push notifications. Friends see a badge for new invites instead.
- **Google and Apple sign-in** are off and untested (Step 4.6).
- **CAPTCHA** is not supported (Step 4.5).
- **Ads** run on Android and iOS only. Server-side verification is ready but off until you set it up (Step 7).
- **Stages** are hand-built cards: a fourth stage needs app changes (see "Add a level").
- **Names** are checked against a short list of blocked words (the table `private.blocked_name_words`), not a full profanity filter.
- **The weekly race** has no prizes: it ranks points only.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| `1_schema.sql`: "Word'It needs Postgres 15 or newer" | Create a new Supabase project: new projects run a newer Postgres. |
| `1_schema.sql`: "This project already has a table public.stages that is not Word'It's" | The project is not empty. Create a new Supabase project and run it there. |
| `2_levels.sql`: "Put your Project URL in the EDIT HERE line first" | Replace the address in the EDIT HERE line with your Project URL, keeping the quotes (Step 2.3). |
| `2_levels.sql` or `3_economy.sql`: "Run 1_schema.sql first" or "Run 2_levels.sql first" | Run the files in order, 1 to 3 (Step 2). |
| The game says it could not start, or keeps loading | Check that anonymous sign-ins are on (Step 4.1), CAPTCHA is off (Step 4.5), the `game` function is deployed (Step 5), and the two addresses in Steps 6.1 and 6.2. |
| Every game action fails, and the function's logs show `401 Invalid JWT` | Turn off JWT verification for the `game` function (Step 5). |
| An action fails for a while, and the function's logs show `rate limited` | That player went over a rate limit and can try again after the wait. If normal play reaches a limit, raise it (see "Customising"). |
| Pictures don't show | Run `4_verify_install.sql`: row 11 must show your project's address and row 13 must say PASS (Steps 2.3 and 3). For the stage cards and the loading cover, check Steps 6.3 and 6.4. |
| `4_verify_install.sql`, row 13: "missing, for example …" | Those pictures aren't in the bucket, or sit at another path. Upload each one into the folder its path names, such as `nature/p001/` (Step 3). |
| No code email arrives | Set up custom SMTP (Step 4.2) and check the spam folder. The rate limits allow one code a minute per player (Step 4.4). |
| The email has a link instead of a code | Update both email templates (Step 4.3). |
| The code is refused | Use the newest code, within 10 minutes. The Email OTP Length in Supabase must match `otpLength` (Steps 4.1 and 6.6). |
| A buy fails with "… now costs N coins" | The card's price differs from `3_economy.sql`: change the card or the file (see "Customising"). |
| No ads | There are none on the web or in Run Mode. On a phone, check `enableAds` and the IDs (Step 7). New AdMob apps show few live ads at first. |
| Reward videos always say "Your reward is on its way" | Google's reports don't arrive: check the callback URL, or set `ssv_required = false` in `3_economy.sql` and run it again (Step 7). |
| The game stopped working after a quiet week | Supabase pauses free projects after a week without use. Open the project in the dashboard and restore it, or move to a paid plan. |

## Verifying your download

`CHECKSUMS.txt` lists a SHA-256 fingerprint for every file. To check one on Windows, run `certutil -hashfile sql\1_schema.sql SHA256`; on macOS or Linux, `shasum -a 256 sql/1_schema.sql`. The result must match the list.

## Services, packages and costs

| What | Used for | Cost |
|---|---|---|
| Supabase | Database, sign-in, picture storage and Edge Functions | Free plan to start (a free project pauses after a week without use); Pro from $25 a month (https://supabase.com/pricing) |
| An SMTP service, such as Brevo | The 6-digit code emails | Brevo is free up to 300 emails a day |
| Google AdMob | Reward videos and the optional ad between levels | Free; Google pays you for the ads players see |
| RevenueCat (optional) | Only if you add sales for money later | Free up to $2,500 in monthly tracked revenue, then 1% (https://www.revenuecat.com/pricing) |

The FlutterFlow project uses these packages: `supabase_flutter` (FlutterFlow's Supabase integration), `google_mobile_ads` (FlutterFlow's AdMob integration), `lottie` (animations), and `just_audio` ^0.10.4 and `audio_session` ^0.2.2 (music and sounds, in custom code).

## Support

Questions or stuck on setup? Email **thecapstoneers.official@gmail.com**.

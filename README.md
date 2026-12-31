# SDU Health Capital 0.4.1

**Lead author** — Anna Schneider-Kamp

Research preview for fictional data. This independent Flutter application uses the two assessment activities from the NephrOn development tree. It has no patient account, care service, MCP access, treatment plan, staff dashboard or automated study sync.

## Language and section navigation

Choose English, Dansk, Italiano, Română, Slovenčina or Español at launch and when starting a fresh response after submission. Change language in Settings while working. Answers, drawing order and free text are retained. Earlier messages and participant text stay in their original language.

In Settings → Questionnaire order, shuffle sections, questions within sections and answer options independently. All three are off by default. Display numbers follow the presentation order. Submitted responses with randomization include `questionnaireOrder.sections` (ordered groups of canonical question IDs) and `questionnaireOrder.options` (zero-based option indices in presentation order). Saved responses retain their order across restarts, language switches and amendments.

When leaving a questionnaire section with missing answers, return to its first unanswered question or explicitly skip the remainder. Partial responses are allowed.

Language choices include offline flags from [flag-icons 7.10.0](https://github.com/lipis/flag-icons) ([MIT license](assets/flags/LICENSE.txt)).

Edit the six UTF-8 JSON files in [assets/languages](assets/languages). Keep question IDs, option indices, resource numbers and numbered placeholders stable. Run `flutter test test/languages_test.dart` after edits.

The non-English catalogs are working translations for review. The questionnaire follows the [published English supplement](https://doi.org/10.3389/fpubh.2026.1829250.s001). The Italian, Romanian and Slovak drawing labels take account of the [D5.1 drawing sheets](https://zenodo.org/records/15863743). The Spanish and Danish drawing labels are app translations. The Italian, Romanian, Slovak and Spanish questionnaires adapt CPW D5.3, *Development of the HCQ*, v2, appendices 2–5. All languages share the English questionnaire’s 56 questions, optional participant ID and answer indices. The digital version retains both workplace questions omitted in the Italian appendix, aligns the ethnicity and education choices, and uses the family-history choices for Spanish 5.1 where the appendix repeats 5.2’s options. Italian 3.8 is translated from English because the Italian appendix prints it in Spanish. Danish uses the published English questionnaire. These are digital adaptations, without independent linguistic validation. Obtain linguistic and study-team review before collecting research data.

## Try it

1. Open **My resources** to record HCQ responses or **My priorities** to make a digital 12-CDT drawing. Chat, HCQ and 12-CDT are available in any order. Settings lets you disable shuffling for new responses. A completed exchange checks off chat. Saving an assessment checks it off, even when partial. Reopen any activity to edit it. A drawing can have a note and nine HCQ items support “Other” text. There is no separate journal.
2. Choose a model under **Settings → Chat settings**. Select **Open chat** or open an entry and choose **Discuss this entry**. Check the context. Structured choices outside HCQ section 1 and priority rankings can be shared. Drawing notes and HCQ write-ins are selected separately by default for the chosen entries. Uncheck them before starting to exclude them. Participant ID, numeric responses, raw coordinates and edit history are excluded. Anything typed into chat is part of the conversation.
3. For offline use, download a public GGUF once. Gemma 4 E4B Q4_K_M is the default on fresh setups (4.98 GB plus inference memory). The last selected installed model takes precedence. Gemma 4 E2B Q4_K_M is about 3.11 GB. LFM2.5 1.2B Thinking is about 731 MB and Qwen 3.5 0.8B about 533 MB. Presets verify SHA-256. Custom Hugging Face repositories require a compatible model. Downloads contact Hugging Face. Check device memory, model terms and study approval before use. No model is bundled. Local inference uses llama.cpp through llamadart.
4. Alternatively select [SDU UCloud AI](https://docs.cloud.sdu.dk/inference/ai-access.html) and supply a model name and an inference key. The key stays in memory until you quit the app or save an on-device configuration. Sending a message sends the selected summary, conversation context and prompt to https://ai.cloud.sdu.dk/v1/chat/completions without a second confirmation. Verify study authorization, endpoint and data handling before using real information. Completed standalone exchanges are saved with the response. On-device and UCloud AI histories are kept separate. Guided chats are saved with their drawing.
5. Use **Review submission** at the end of the checklist. You may review a partial submission earlier. Remote conversations are excluded. All available assessments and eligible transcript are preselected. Uncheck entries individually, remove participant IDs, or remove all assessment notes and write-ins together. These controls do not redact identifiers typed in chat. Check the full JSON preview before confirming.
6. Enter a study administrator's upload-only HTTPS File Drop share on nextcloud.sdu.dk locally. Only use the optional share password. The link can be remembered in secure storage. Nothing is sent to Nextcloud until confirmed. The client sends a single JSON file with a random name via WebDAV and refuses redirects. The health-capital-v1 records contain instrument identifiers and answers, circles and optional note, or completed user/assistant messages. The export omits the local display date. When selected, response history includes precise UTC timestamps. Deleting a local entry does not delete any submitted copy.

## Drawing and area

Under **My priorities**, choose **Circle** or **Freehand**. You can mix tools and revisit each number. Trace one loop with a finger, pen or mouse. Small gaps close automatically. A rejected trace leaves the last accepted shape intact. Resource descriptions are plain-language prompts written for the apps. They are not validated additions to the original research instrument.

The live value estimates the enclosed area as a percentage of the board. Review ranks by share of the combined areas, counting overlaps in full. The app samples up to 192 vertices on a board of radius 1,000. It measures the saved polygon by the shoelace formula. Guided circles use πr². Study exports keep 12-CDT-digital-1 for circle-only drawings. A mixed or freehand drawing uses 12-CDT-digital-2, with each entry in circles holding either x, y and r or an outline of integer coordinate pairs. Timestamps are stored in the separate response history. Chat can use selected ranks and the names of undrawn resources.

## Development

Use Flutter 3.47.5, CocoaPods and Xcode on macOS, or Android SDK and JDK 21. Run flutter pub get, flutter analyze, flutter test and flutter build macos --release. Use lib/main.dart for application builds. Apple minima are macOS 13.3 and iOS 16.4. The desktop workflow runs fixture tests and builds Linux and Windows x64 archives. Linux requires GTK 3, libsecret and a working secret service. For a signed Android release, set HEALTH_CAPITAL_ANDROID_KEYSTORE and HEALTH_CAPITAL_ANDROID_PASSWORD outside the repository and use the healthcapital key alias. Without those settings the release APK is unsigned. Device storage uses AES-GCM with a random key in platform secure storage. Keep device backups and access policies in mind. No recovery server is provided.

Tests use synthetic records and mock transfers. Native smoke testing used a local LFM model on macOS. No live study File Drop or inference key has been tested. Validate retention, permissions, model terms, naming and privacy arrangements before a participant pilot. This is a reflection tool and has no clinical validation.

## Sources

Adapted to interactive English questions from the [CPW Health Capital Questionnaire supplement](https://doi.org/10.3389/fpubh.2026.1829250.s001) by Anna Schneider-Kamp, Anum Ilyas, Stine Lyngsø Beltoft, Sonja Wehberg and Søren Askegaard (2026), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The [12 Circles Drawing Technique](https://doi.org/10.1177/16094069261417903) by Beltoft, Nielsen, Askegaard and Schneider-Kamp (2026) is adapted to digital circles and area ranks. The 12-CDT article is [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). The project owner confirms use of the 12-CDT in this app. Retain the publication credits and document permission scope for any wider distribution. No endorsement is implied. See in-app licenses and tool/llama.cpp.txt for third-party software.

## Visual guidance

Each HCQ section has an illustrated heading and a matching thumbnail in review. The item wording and response options are unchanged. In the 12-CDT editor, the resource list and saved reviews, use the question mark for three everyday examples per resource. [Review the English and Italian text and sources](packages/twelve_cdt/EXAMPLES.md). The examples and illustrations are additions to the digital adaptation.

## Full-screen drawing and response history

Choose Circle or Freehand and use the expand icon. Draw with one finger. Use two fingers to pinch or pan from 1× to 8×, or use the zoom buttons and the hand tool. Tap Fit to return to the whole board. Leaving full screen preserves the drawing. View changes never alter the measured area.

A saved assessment can include a history object. Its startedAt and completedAt fields are the device clock in UTC at editor creation and saving. The events array gives the order of changes. Each element contains at (UTC), item (HCQ question ID or one-based resource number as a string), action and value. Time differences include idle time and are sensitive to device clock changes. The device displays local time. No history is invented for older entries.

- HCQ events are answer, change and clear. Each saved selection is a complete snapshot. A valid typed field commits on leaving the field, submission, page change or after 1.2 seconds without typing. Its timestamp is the last edit. A pause can retain a partial entry. Changes within that interval are grouped. An earlier ID or write-in can remain in history even if cleared.
- Drawing events are draw, redraw, resize, move and clear. Completed strokes and slider adjustments store the whole resulting shape. A clear has a null value. Earlier shapes remain in the history. No pressure, zoom gestures, rejected strokes or per-keystroke note histories are collected.
- Opening Response history on a saved record shows the sequence. Back and Save preserve the same encrypted response. Resume updates it in place. New starts a separate response. In-progress responses use completedAt for the latest saved snapshot. Chat can include structured answers, drawn priorities and open resources. Valid partial records can be selected for confirmed study sharing. Partial drawings without an explicit zero use 12-CDT-digital-3, with null for each omitted resource in the fixed 12-slot array. Only drawn shapes count towards area shares and ranks. History is excluded from chat summaries. Use synthetic data until participant information, storage and retention have been reviewed.

Study review preselects Include response history. Uncheck it to share final responses only. The participant ID and write-in switches also filter historical values. These switches do not redact text typed separately in a chat.

## Guided 12-CDT reflection

Include the “Still open” item in chat setup and send the suggestion about remaining priorities or ask for help with the remaining resources. The app opens the first unanswered resource in the saved drawing order. Each opening question is written in advance. The selected model handles follow-ups using only the current resource and its own discussion. Next advances, Skip leaves the resource available for later, and Revisit returns to a previous question. Pause switches back to general chat with the selected context. Discussion progress lasts for the current chat and never changes the drawing. A shared local transcript includes the visible navigation turns.

The offline macOS test entry point in tool/guide_fixture.dart requires the downloaded Gemma 4 E4B Q4_K_M preset. It uses synthetic inputs and the same inference engine as the app. Build the user-facing app from lib/main.dart.

## Moving between 12-CDT resources

Auto-advance starts off. Its switch applies to this drawing across ordinary and full-screen views. When enabled, after a successful stroke or an explicit zero the editor highlights the resource for 600 ms, then selects the next unanswered resource in order, wrapping around if needed. The 12 segments represent individual resources. Use the curved arrow to edit the previous shape or the resource picker to jump directly to another one. The slider allows repeated adjustments until Next. After the last stroke, review opens without submitting or sharing anything.

### Guided chats in the drawing editor

Open **Guided chat** in the 12-CDT editor. Each sent message is saved immediately with the encrypted drawing, even before the first shape. Responses include the resource number, opening question, model location, message, reply when received and UTC timestamps. Unsent drafts stay in memory. Open **My circles → Guided chats** to review them or resume an unfinished drawing to continue. Only recent completed exchanges for the same resource and model location are used as model context. Deleting the drawing deletes its chats.

For a valid selected drawing, **Include on-device guided chats** starts checked in the study review. Turn it off to omit all guided chats. This setting is independent of notes and write-ins. Remote exchanges are always excluded from study submission.

### Drawing settings

Open Settings from the home screen. New 12-CDTs start in Freehand mode with a freshly shuffled resource order and auto-advance off. Circle mode and auto-advance are adjustable in the editor unless you disable the respective choice. The defaults apply to new drawings. A locked setting overrides the editor choice on resume without converting existing shapes. These are interface preferences, not password-protected restrictions.

Resource numbers stay fixed. The list, progress bar, Next, Skip and guided discussion use the drawing’s saved order. The resourceOrder array in a new drawing records the sequence of one-based resource IDs for study review. Older drawings retain the original 1–12 order.

### Archive and amendments

After SDU Nextcloud confirms an upload, the encrypted archive keeps the full local response alongside the exact submitted JSON and receipt. The next checklist starts empty. Open Archive to inspect a version or amend a separate copy. Save & return leaves the amendment in the archive and restores your active checklist. Resubmitting creates a new file with the earlier receipt in amendsReceipt. Check the selection each time. The archive is accessible to anyone using the unlocked app. Use fictional data only.

Earlier installations keep the latest entry per activity on the checklist. Older attempts are separate entries in Archive. They have no submission receipt.

### Drawing prompts

The English and Italian resource labels, brief explanations and optional examples follow the twelve topics in [Beltoft et al. (2026)](https://doi.org/10.1177/16094069261417903) and [Cancer Prevention at Work, D5.1, pp. 43–52](https://doi.org/10.5281/zenodo.15863743). The guided chat uses the same topics. Each circle expresses how much something matters to the participant’s health. Its size does not measure how much of a resource the person has. The examples and prompts are aids written for this app.

The paper protocol allows a circle outside the boundary to indicate no importance. In the app, select **Not important to me**. This counts as an answer with zero area. Tap again to clear it or draw to replace it. The guide moves past answered items. Review lists these answers separately from ranked shapes and unanswered items.

Exports containing this choice in the response or included history use `12-CDT-digital-4`. Each zero is stored as `{"notImportant":true,"area":0}` in its existing resource slot. A blank remains `null`. The time-stamped history records a `notImportant` event when the choice is made. Earlier response formats remain readable.

## Browser preview (0.4.1)

Use fictional responses in a dedicated browser profile. Open the preview over HTTPS or loopback. The web app shares the native checklist, questionnaire, freehand and circle editor, guided chat, review and amendment screens.

- Responses and their history are encrypted using Web Crypto AES-GCM in IndexedDB. A fresh non-exportable key is stored beside each encrypted snapshot. Anyone using the profile and scripts on the same origin can access the records through browser APIs. Project paths on a shared Pages host do not isolate data. Use a dedicated approved origin before collecting participant information.
- Save in one tab. A stale tab will refuse to replace a newer snapshot. Clearing site data, eviction or closing private browsing can remove responses and model files. Settings use browser preferences. File Drop links can be remembered in memory until reload. API keys stay in memory.
- Local chat is experimental. A compatible browser needs origin-private file storage, enough free space and sufficient WebAssembly/GPU memory. Smaller models are preferable on constrained devices. The build downloads and checks the pinned llamadart bridge. Models download separately from Hugging Face when requested. A deployment without cross-origin isolation should expect single-threaded operation.
- UCloud AI and Nextcloud File Drop require the services to allow cross-origin requests from the deployed site. The preview has no proxy or built-in credentials. No upload is final until the server confirms creation. A failure to read the response can occur after delivery. Verify receipt before retrying.

### Reproduce the Pages artifact

Use Flutter 3.47.5, Chrome, Node.js with npm and Python 3. Run from the repository root.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
bash tool/browser_tests.sh
bash tool/build_web.sh
bash tool/check_web.sh
```

The smoke test serves the compiled project at the Pages subpath on loopback. It uses a fresh browser, blocks off-site requests, reopens a fictional draft after reload and checks encrypted storage and conflicting tabs. Test traffic never requires a live inference account or study destination.

The Health Capital web workflow builds and tests on pushes to main and manual dispatch. The artifact contains only build/web. Enable Pages with GitHub Actions as source on a supported plan to deploy main automatically under /HealthCapital/. When Pages is unavailable the workflow retains the tested artifact and skips deployment. Do not change the source repository visibility to enable hosting.

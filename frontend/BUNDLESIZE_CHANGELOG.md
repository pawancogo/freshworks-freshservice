# Bundle size Changelogs

All changes to bundled file size limits in FS (enforced through ember-cli-bundlesize) will be documented in this file.

<!--
Please follow below format

### ( date )
- **<bundle_name>**: bundle size increased from <from> to <to> in PR <PR_link> (threshold increased from <from> to <to>). <any additional info>
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/)

Note: current bundle size is available in https://github.com/freshdesk/itildesk/actions?query=event%3Aschedule -> Frontend CI
-->
### ( 21 Apr 2026 )
- **admin.css**: threshold increased from 95kb to 100kb in PR [#38335](https://github.com/freshdesk/itildesk/pull/38335).

### ( 22 Mar 2026 )
- **inline-svg**: bundle size reached 326.8KB (brotli), above the 325KB threshold (threshold increased from 325KB to 350KB) in PR [#38031](https://github.com/freshdesk/itildesk/pull/38031). Increase due to added icons for service health status.

### ( 14 Mar 2026 )
- **knowledge-insights.css**: knowledge-insights.css limit breached by 0.01KB hence upped the limit from 5KB to 10KB.

### ( 27 Jan 2026 )
- **task-global-search-filter.css**: added task-global-search-filter.css with size of 5kb.

### ( 27 Oct 2025 )
- **inline-svg**: bundle size increased from < 280KB to 310.28KB (threshold increased from 285KB to 350KB). Increase due to introduction of dew icons.

### ( 27 Apr 2026 )
- **admin.css**: bundle size increased from < 95kb to 95.03kb in PR https://github.com/freshdesk/itildesk/pull/40363 (threshold increased from 95kb to 100kb).

### (21 May 2026 )
- **agents-skills.css**: bundle size increased from 5kb to 6kb

### (25 Sep 2025)
- **freshservice.css**: bundle size increased from 105KB to 125KB

### (16 Sep 2025)
- **inline-svg**: bundle size got increased from < 275KB to 275.34KB in PR [ProjectTiger-Reskinning Tables](https://github.com/freshdesk/itildesk/pull/33916) due to an addition of new svg ivon for table columm customizer (so the threshold was increased from 275kb to 280kb).

### (11 Sep 2025)
- **freshservice.js**: bundle size increased from 1.85MB to 2MB  in PR https://github.com/freshdesk/itildesk/pull/37024 (threshold is same 1.85MB)

### (11 Sep 2025)
- **freshservice.js**: bundle size increased from 1.76MB to 1.85MB  in PR https://github.com/freshdesk/itildesk/pull/34422 (threshold is same 1.76MB)

### (8 Sep 2025)
- **freshservice.js**: bundle size increased from 1.75MB to 1.76MB

### (25 Aug 2025)
- **freshservice.css: bundle size increased from 100kb to 100.15kb in PR [[FS-301395][FS-301396] - requester profile slider](https://github.com/freshdesk/itildesk/pull/33781) (threshold increased from 100kb to 105 kb)

### ( 27 Jun 2025 )
- **freshservice.js**: bundle size increased from 1.7MB to 1.75MB (threshold increased from 1.67MB to 1.7MB).

### ( 2 Jun Feb 2025 )
- **freshservice.js**: bundle size increased from 1.53MB to 1.6MB (threshold increased from 1.65MB to 1.67MB).

### ( 2 Jun Feb 2025 )
- **journeys.css.css**: added journey.css with size of 10kb.

### ( 30 May 2025 )
- **freshservice.js**: bundle size increased from 1.65MB to 1.7MB (threshold increased from 1.65MB to 1.7MB).

### ( 20 Apr 2025 )
- **freshservice.js**: bundle size increased from 1.53MB to 1.6MB (threshold increased from 1.6MB to 1.65MB).

### ( 3 Feb 2024 )
- **knowledge-insights.css**: added knowledge-insights.css with size of 5kb.

### ( 7 Jan 2025 )
- **clients.css**: Added a new file clients.css with size 6.13KB and threshold 50KB.
- **freshservice.js**: bundle size increased from 1.5MB to 1.53MB (threshold increased from 1.55MB to 1.6MB).

### ( 11 Dec 2024 )
- **admin.css**: bundle size increased from < 80kb to 90kb (threshold increased from 80kb to 90kb).

### ( 12 Dec 2024 )
- **freshservice.js**: bundle size increased from 1.47MB to 1.5MB (threshold increased from 1.5MB to 1.55MB).

> Till here the size of the bundles were measured with gzip compression, From now on it will be measured in brotli

### ( 05 Jul 2024 )
- **inline-svg**: bundle size increased from < 270kb to 270.45KB in PR [Servicebot "Enable Features" modal on install msteams app](https://github.com/freshdesk/itildesk/pull/23043) (threshold increased from 270kb to 300kb).
- **freshservice.css**: bundle size increased from < 120KB to 120.12KB in PR [Servicebot "Enable Features" modal on install msteams app](https://github.com/freshdesk/itildesk/pull/23043) (threshold increased from 120KB to 150KB).

### ( 1 Jul 2024 )
- **inline-svg**: bundle size increased from < 270KB to 273.44KB (threshold increased from 270KB to 300KB).

### ( 10 Dec 2023 )
- **freshservice.css**: bundle size increased from < 100KB to 101.14 (threshold increased from 100KB to 105KB).

### ( 02 Aug 2023 )
- **admin.css**: bundle size increased from < 65kb to 65.77KB (threshold increased from 65kb to 80KB).

### ( 24 July 2023 )
- **freshservice.js**: bundle size increased from < 2050KB to > 2050KB (threshold increased from 2050KB to 2400KB).

### ( 6 July 2023 )
- **freshservice.js**: bundle size increased from < 2000KB to > 2000KB (threshold increased from 2000KB to 2050KB).

### ( 29 May 2023 )
- **freshservice.js**: bundle size increased from < 1900KB to 1960KB (threshold increased from 1900KB to 2000KB).

### ( 11 Apr 2023 )
- **freshservice.js**: bundle size increased from < 1750KB to 1752KB (threshold increased from 1750KB to 1900KB).

### ( 7 Jan 2023 )
- **admin.scss**: bundle size increased from < 50kb to 53.47 (threshold increased from 50kb to 60kb).

### ( 16 November 2022 )
- **freshservice.js**: bundle size increased from < 1550KB to 1552KB (threshold increased from 1550KB to 1750KB).

### ( 09 September 2022 )
- **lazy-loaded-files**: bundle size increased from < 825KB to 861.41KB (threshold increased from 825KB to 894KB). Increase due to addition of full calendar library.

### ( 09 September 2022 )
- **lazy-loaded-files**: bundle size increased from < 700KB to 52.5kb (threshold increased from 700KB to 772.33KB). Increase due to addition of codemirror library For Portal Customization Code editor

### ( 07 Sep 2022 )
- **projects.css**: bundle size increased from < 5KB to 5.09KB (threshold increased from 5KB to 10KB).

### ( 07 Sep 2022 )
- **inline-svg**: bundle size increased from < 215KB to 219.24KB (threshold increased from 215KB to 270KB). Increase due to fr project prebuilt template inline svg icons.

### ( 22 July 2022 )
- **vendor.css**: bundle size increased from < 30KB to 58.1KB (threshold increased from 30KB to 75KB). Increase due to Team Huddle styles.

### ( 11 July 2022 )
- **freshservice.js**: bundle size increased from < 1270KB to 1290KB (threshold increased from 1270KB to 1550KB).

### ( 21 June 2022 )
- **lazy-loaded-files**: bundle size increased from < 615KB to 688.52KB (threshold increased from 615KB to 700KB).

### ( 25 May 2022 )
- **lazy-loaded-files**: bundle size increased from < 550KB to 52.5kb (threshold increased from 596.12KB to 615KB). Increase due to dhtmlx-scheduler.

### ( 12 May 2022 )
- **inline-svg**: bundle size increased from < 200KB to 201.11KB (threshold increased from 200KB to 215KB).

### ( 5 May 2022 )
- **lazy-loaded-files**: bundle size increased from < 500KB to 534.71KB (threshold increased from 500KB to 550KB).

### ( 20 Apr 2022 )
- **freshservice.css**: bundle size increased from < 65kb to 65.6KB (threshold increased from 65kb to 70KB). Approximately 3KB increased because of new ticket module

### ( 19 Apr 2022 )
- **inline-svg**: bundle size increased from < 100KB to 182.09KB (threshold increased from 100KB to 200KB).

### ( 1 Mar 2022 )
- **vendor.css**: bundle size increased from < 20KB to 25.02KB (threshold increased from 20KB to 30KB).

### ( 27 Jan 2022 )
- **admin.scss**: bundle size increased from < 34kb to 35.8kb (threshold increased from 34kb to 40KB).

### ( 20 Oct 2021 )
- **freshservice.js**: bundle size increased from < 690KB to 707.9 (threshold increased from 690KB to 1000KB).

### ( 4 Aug 2021 )
- **freshservice.js**: bundle size increased from < 550KB to 586.4 (threshold increased from 550KB to 690KB).
- **freshservice.css**: bundle size increased from < 90kb to 93kb (threshold increased from 90kb to 115KB).

### ( 3 Aug 2021 )
- **freshservice.js**: bundle size increased from < 500KB to 501.83KB (threshold increased from 500KB to 510KB).

### ( 27 Jul 2021 )
- **freshservice.css**: bundle size increased from < 75KB to 76.8KB (threshold increased from 75KB to 80KB).
- **inline-svg**: bundle size increased from < 65kb to 68.28kb (threshold increased from 65kb to 80KB).

### ( 17 Jun 2021 )
- **inline-svg**: bundle size increased from < 50kb to 52.5kb (threshold increased from 50kb to 65kb)
- **freshservice.css**: bundle size increased from < 60kb to 62.2kb (threshold increased from 60kb to 75kb)
import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { UPLOADED_STATUS } from 'freshservice/constants/admin/service-request/manage-translation';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { UPLOAD_STATUS_MAPPING } from 'freshservice/constants/admin/service-request/manage-translation';
import { run } from '@ember/runloop';
import ENV from 'freshservice/config/environment';
import { htmlSafe } from '@ember/template';

export default class ModuleServiceRequestManageTranslation extends Component {
	@service store;
	@service infinity;
	@service announcer;
	@service intl;
	@service moment;
	@service fetch;
	@service dateTimeFormats;
	@service currentUser;
	@service flashMessages;

	@tracked showUploadModal = this.args.showUploadModal || false;
	@tracked selectedLanguage = this.args.selectedLanguage;
	@tracked supportedLanguages = [];
	@tracked primaryLanguage;
	@tracked baseLangDownloadDisabled = false;
	@tracked initialLoad = true;
	@tracked lastRefreshed;
	@tracked refreshInterval = ENV.environment === 'test' ? 1 / 60 : 1; // 1 min


	maxInterval = 15 //15min
	wsPrefix = workspaceUrlPrefix();
	hasGlobalSettingsAccess =  this.currentUser.hasAbility('admin_tasks', GLOBAL_WORKSPACE_DISPLAY_ID);
	supportedLangLink = "https://support.freshservice.com/en/support/solutions/articles/232303-list-of-languages-supported-in-freshservice";
	uploadStepsLink = "https://support.freshservice.com/en/support/solutions/articles/50000010303";
	uploadStatusMapping = UPLOAD_STATUS_MAPPING;
	serviceCatalogUrl = `/${this.wsPrefix}catalog/items`
	refreshTask;

	constructor() {
		super(...arguments);
		this.fetchLanguageList.perform();
	}

    get breadcrumbs() {
        return [
            {
                title: this.intl.t("thp_plan.compare_plans.features.service_catalog"),
                testId: "service-catalog",
                href: this.serviceCatalogUrl
            },
            {
                title: this.intl.t("fs.service_request.manage_translation.heading"),
                testId: "manage-translation-heading"
            }
        ]
    }

	get formattedSupportedLang() {
		return this.supportedLanguages.map(lang => {
			const dateFormat = this.dateTimeFormats.getFormat["dateTimeAtWithoutSecsAt"];
			const statusObj = UPLOADED_STATUS[lang.status || 'not-uploaded'];
			const obj = {
				...lang,
				name: lang.language,
				updatedDate: lang.last_uploaded_on ? this.moment.moment(lang.last_uploaded_on).format(dateFormat) : '--',
				...statusObj
			}
			return obj;
		})
	}

	get showLoader() {
		return this.initialLoad && this.fetchLanguageList.isRunning;
	}

	get lastRefreshedTime() {
		return this.lastRefreshed.format(this.dateTimeFormats.getFormat["timeWithHourMin"]);
	}

	get refreshedTooltiptext() {
		const nextRefresh = this.moment.moment(this.lastRefreshed).add(this.refreshInterval, 'minutes').format(this.dateTimeFormats.getFormat["timeWithHourMin"]);
		return htmlSafe(this.intl.t("fs.service_request.manage_translation.last_refreshed_msg", {
			lastRefreshed: this.lastRefreshedTime,
			nextRefresh
		}));
	}

	@(task(function* (reset) {
		yield this.fetch.request(`${this.wsPrefix}service_catalog/manage-translations/languages`)
			.then((res) => {
					this.supportedLanguages = res.translated_languages;
					this.primaryLanguage = {
						code: res.base_language.code,
						name: res.base_language.language
					}
					this.initialLoad = false;
					if(reset) {
						this.refreshInterval = 1;
						run.cancel(this.refreshTask);
					}
					const inProgressLangPresent = this.supportedLanguages.some(lang => lang.status === UPLOAD_STATUS_MAPPING.uploading);
					if(inProgressLangPresent) {
						this.lastRefreshed = this.moment.moment();
						this.refreshTask = run.later(() => {
							this.fetchLanguageList.perform();
							this.refreshInterval = this.refreshInterval + 2 > this.maxInterval ? this.maxInterval : this.refreshInterval + 2;
						}, this.refreshInterval * 60000);
					}
					if(this.showUploadModal) {
						const latestLanguageData = this.formattedSupportedLang.find(lang => lang.code === this.selectedLanguage.code);
						if(this.selectedLanguage.status !== latestLanguageData.status) {
							this.selectedLanguage = latestLanguageData;
						}
					}
        }).catch((err) => {
            const errorMsg = err.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
            this.flashMessages.danger(errorMsg);
        });
	}).drop())
	fetchLanguageList;

	@action
	onEditBtnClick(selected) {
		this.selectedLanguage = selected;
		this.showUploadModal = true;
	}

	@action
	downloadPrimaryLangFile() {
		this.baseLangDownloadDisabled = true;
		this.fetch.request(`${this.wsPrefix}service_catalog/manage-translations/download-master`, { method: 'POST' })
			.then(() => {
				this.flashMessages.info(this.intl.t('fs.service_request.manage_translation.translation_file_download_msg'))
			})
			.catch(err => {
					const errorMsg = err.errors?.[0]?.message || this.intl.t('fs.errors.something_went_wrong');
					this.flashMessages.danger(errorMsg);
			})
			.finally(() => {
				this.baseLangDownloadDisabled = false;
			})
	}

	@action
	closeUploadModal() {
		this.showUploadModal = false;
	}

}

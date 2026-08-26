import ENV from 'freshservice/config/environment';
import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { handleSurveyServRoute } from 'freshservice/utils/modules/surveys/common'
import { CSAT_TOKEN_URL, SURVEY_SERV_MFE_EVENTS,
	 SURVEY_SERV_MFE_CONFIG, SURVEY_LOCALE_MAPPING, COLLECTOR, FREDDY_FEATURE_CONFIG, PERMISSION_ACCESS_MAP, COLLECTOR_TRIGGER_TYPES, SURVEY_UPLOAD_IMAGE_URL, SURVEY_EDIT_REGEX } from 'freshservice/constants/survey-serv';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { SERVICE_DESK_PLACEHOLDER } from 'freshservice/constants/triggers/form';
import translatePaths from 'freshservice/utils/translate-path-value';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';

export default class SurveyServComponent extends Component {
	@service intl;
	@service fetch;
	@service router;
	@service workspaces;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service ('survey-serv') surveyServService;
	@service dateTimeFormats;
	@tracked iframeContentLoading = true;

	mfeEventId = null;
	surveyConfig = {};
	surveyPreferences;
	surveyId = this.args.surveyId;
	surveyPage = this.args.surveyPage;
	workspaceId = this.currentAccount.currentWorkspaceId;
	surveyServOrgin = this.currentAccount.csatSurvey.iframe_origin;
	surveyIframeUrl = this.intl.formatMessage(`${this.surveyServOrgin}/survey/admin?type={page}`, { page: this.surveyPage });
	accountDateFormat = helpdeskDateFormats[this.currentAccount.dateFormat];
	ableToViewCollectorTab = this.currentUser.hasAbility('view_triggers', this.workspaceId);
	ableToCreateSurveys = this.currentUser.hasAbility('create_surveys', this.workspaceId);
	ableToEditSurveys = this.currentUser.hasAbility('edit_surveys', this.workspaceId);
	hasSurveyAssistRole = this.currentUser.hasAbility('survey_assist', this.workspaceId);
	dateTimeFormat = this.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormatted'];
	hasCreateSurveyOnlyAccess = this.ableToCreateSurveys && !this.ableToEditSurveys;

	constructor() {
		super(...arguments);
		this.surveyServService.registerEventHandler({ id: this.surveyPage, callback: this.onIframeEvent });
	}

	get currentMode () {
		return window.mode === 'classic-ui' ? '' : 'dew';
	}

	get surveyTheme () {
		return this.currentUser.isDarkTheme ? 'dark' : 'light'
	}

	getIframeWindow() {
		let iframeContentWindow = document.querySelector('#survey-serv-iframe')?.contentWindow
		if (ENV.environment === 'test') {
			return iframeContentWindow;
		}
		return this.iframeWindowElm.contentWindow || iframeContentWindow;
	}

	async fetchSurveyToken() {
		await this.fetch.request(`ws/${this.workspaceId}/${CSAT_TOKEN_URL}`, { method: 'GET' })
			.then((res) => {
				this.surveyServService.setSurveyToken(res.survey_token);
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}

	async fetchSurveyPreferences() {
		try {
			const response =	await this.fetch.request(`workspaces/${this.workspaceId}/portal-template-preference`, { method: 'GET' });
			this.surveyPreferences = response;
		} catch (error) {
				this.surveyPreferences = null;
				this.flashMessages.danger(this.intl.t('fs.surveys.error_fetching_preference'));
		}
	}

	async uploadSurveyLogo(surveyId) {
		let uploadSurveyLogoUrl = this.intl.formatMessage(SURVEY_UPLOAD_IMAGE_URL, { ws_id: this.workspaceId, id: surveyId });
		await this.fetch.request(uploadSurveyLogoUrl, { method: 'PUT' })
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}

	@action
	setIframeWindow(iframeElm) {
		this.iframeWindowElm = iframeElm;
	}
	
	@action
	onIframeEvent(event) {
		const iframeWindow = this.getIframeWindow();

		switch (event?.data?.name) {
			case SURVEY_SERV_MFE_EVENTS.onload:
				this.mfeEventId = event.data?.detail?.eventId;
				this._onIframeloadSuccess(iframeWindow);
				break;

			case SURVEY_SERV_MFE_EVENTS.route:
				this._onSurveyServRouteChange(event.data);
				break;

			case SURVEY_SERV_MFE_EVENTS.refresh:
				this._onRefreshtoken(iframeWindow);
				break;

			case SURVEY_SERV_MFE_EVENTS.breadcrumb:
				this._handleBreadCrumb(event.data);
				this.args.handleSurveyStateChange?.(event.data);
				break;

			case SURVEY_SERV_MFE_EVENTS.surveyStateChange:
				this.args.handleSurveyStateChange?.(event.data);
				break;

			case SURVEY_SERV_MFE_EVENTS.surveyDeleteStateUpdate:
				this.args.handleSurveyDeleteStateChange?.(event.data);
				break;

			case SURVEY_SERV_MFE_EVENTS.emailCollectorAfterFormSave:
			case SURVEY_SERV_MFE_EVENTS.slackCollectorAfterFormSave:
			case SURVEY_SERV_MFE_EVENTS.teamsCollectorAfterFormSave:
				this._handleCollectorFormSave(event.data);
				break;

			case SURVEY_SERV_MFE_EVENTS.emailCollectorFormChange:
			case SURVEY_SERV_MFE_EVENTS.slackCollectorFormChange:
			case SURVEY_SERV_MFE_EVENTS.teamsCollectorFormChange:
				this._handleCollectorFormChange(event.data);
				break;

			case SURVEY_SERV_MFE_EVENTS.builderTabChange:
				this._handleTabSwitch(event.data);
				break;
		
			default:
				break;
		}
	}

	get listWorkspaces() {
		let workspaces = [];

		if (this.currentAccount.isMultiWorkspaceMode) {
			workspaces = this.workspaces.activeWorkspaces.filter(ws => +ws.id === this.workspaceId || +ws.id === GLOBAL_WORKSPACE_DISPLAY_ID).sort((a, b) => b.id - a.id);
		} else {
			workspaces = this.workspaces.activeWorkspaces.filter(ws => +ws.id === this.workspaceId);
		}

		return workspaces.map(item => ({ id: +item.id, label: this.intl.t("fs.surveys.accordian_ws_title", { ws_name: item.name }) }));
	}

	async _onIframeloadSuccess(iframeWindow) {

		if (this.args.iframePublicPage) {
			this.surveyConfig['component'] = this.surveyPage;
			this.surveyConfig['survey'] = this.args.surveyData;
			this.surveyConfig['theme'] = this.surveyTheme;
			this.surveyConfig['mode'] = this.currentMode;
			this.surveyConfig['response'] = this.args.responseData ?? null;
		}
		else {
			// Ensure survey token and preferences are loaded as needed
			const tasks = [];
			if (!this.surveyServService.surveyToken) {
				tasks.push(this.fetchSurveyToken());
			}
			if (this.currentAccount.msp) {
				// For msp, we need to fetch portal preferences for the current workspace/client instead of taking it from the account bootstrap
				// in future we can remove this check and have common code for both msp and itsm mode
				tasks.push(this.fetchSurveyPreferences());
			}
			await Promise.all(tasks);

			this.surveyConfig = deepCloneNestedObject(SURVEY_SERV_MFE_CONFIG(this.currentAccount, this.currentUser, this.intl, this.accountDateFormat, this.dateTimeFormat, this.args.surveyWorkspaceId));
			this.surveyConfig['surveyServAuthInfo'].jwt_token = this.surveyServService.surveyToken;
			this.surveyConfig['component'] = this.surveyPage || 'list';
			this.surveyConfig['surveyId'] = this.surveyId;
			this.surveyConfig['theme'] = this.surveyTheme;
			this.surveyConfig['mode'] = this.currentMode;
			//set roles
			let surveyAccessRoles = [];
			for (const [permission, accessLevel] of Object.entries(PERMISSION_ACCESS_MAP)) {
				// Check if the user has the permission using hasAbilities
				if (this.currentUser.hasAbility(permission, this.workspaceId)) {
					surveyAccessRoles.push(accessLevel);
				}
			}

			this.surveyConfig['access'] = surveyAccessRoles;

			if(this.surveyServService.addWriteAccessWhileCreating) {
				surveyAccessRoles.push('survey:write')
				this.surveyServService.addWriteAccessWhileCreating = false;
			}
			
			// survey freddy feature is not supported in msp release 1
			if (!this.currentAccount.msp && this.currentAccount.isSurveyAssistEnabled && this.hasSurveyAssistRole) {
				this.surveyConfig['hostConfig']['accountMeta'] = {
					'enabled_features': FREDDY_FEATURE_CONFIG
				};
			}

			if (this.surveyConfig['component'] === 'list') {
				this.surveyConfig['hostConfig'].workspaces = this.listWorkspaces;
			}

			if (this.surveyConfig['component'] === 'builder') {
				let supportedLanguages = [];

				this.currentAccount.secondaryLanguages.forEach(lang => {
					if (SURVEY_LOCALE_MAPPING[lang]) {
						supportedLanguages.push(SURVEY_LOCALE_MAPPING[lang]);
					} else {
						supportedLanguages.push(lang);
					}
				});

				this.surveyConfig['hostConfig'].supportedLanguages = supportedLanguages;
				this.surveyConfig['hostConfig'].placeholders = {
					'surveyPlaceholders': translatePaths(SERVICE_DESK_PLACEHOLDER, this.intl)
				};

				const preferences = this.surveyPreferences?.['template_preferences'] || this.currentAccount.portalTemplatePreference;
				const portalName = this.surveyPreferences?.name || this.currentAccount.portalName;
				const survey_layout = this.surveyPreferences?.survey_layout || "card";
				const header_alignment = this.surveyPreferences?.header_alignment || "center";

				this.surveyConfig['survey'] = {
					ui_branding: {
						name: portalName,
					},
					theme: {
						palette: {
							button_focus: preferences?.textColor,
							button_text: preferences?.nav_background,
							survey_background: preferences?.bg_color,
							question_background: preferences?.nav_background,
							question_text: preferences?.textColor,
							message: preferences?.secondaryColor,
							title: preferences?.textColor
						}
					},
					meta: {
						survey_layout: survey_layout,
						header_alignment: header_alignment,
					},
				};

				this.surveyConfig['hostConfig'].tabOptions.collector.hidden = !this.ableToViewCollectorTab;
			}

			if (this.surveyConfig['component'] === 'email' || this.surveyConfig['component'] === 'slack' || this.surveyConfig['component'] === 'teams') {
				this.surveyConfig['role'] = this.args.role;
				this.surveyConfig['collectorId'] = this.args.collectorId;
				this.surveyConfig['hostConfig'].collectorTriggerType = COLLECTOR_TRIGGER_TYPES[this.args.triggerType];
				this.surveyConfig['hostConfig'].placeholders = {
					'emailPlaceholders': this.args.emailPlaceholders
				};
			}
		}

		this._sendMessageToIframe(iframeWindow, { name: SURVEY_SERV_MFE_EVENTS.init, data: this.surveyConfig, eventId: this.mfeEventId });
		this.iframeContentLoading = false;
	}

	async _onRefreshtoken(iframeWindow) {
		await this.fetchSurveyToken();

		this._sendMessageToIframe(iframeWindow, {
			name: SURVEY_SERV_MFE_EVENTS.setData, data: {
				"jwt_token": this.surveyServService.surveyToken
			},
			eventId: this.mfeEventId
		});
	}

	_sendMessageToIframe(iframeWindow, data) {
		iframeWindow.postMessage(data, this.surveyServOrgin);
	}

	async _onSurveyServRouteChange(data) {
		const subType =  data?.detail?.data?.subType;

		if(subType === 'SURVEY_LIMIT_EXHAUSTED') {
			this.flashMessages.danger(this.intl.t('fs.surveys.errors.survey_limit_exhausted'));
		}

		//Redirection from new route to edit route while creating
		if (data?.detail?.component === "builder" && data?.detail?.type === "SURVEY-EDIT") {
			this.hasCreateSurveyOnlyAccess && (this.surveyServService.addWriteAccessWhileCreating = true);
		}

		handleSurveyServRoute(data, this.router, this._handleTabSwitch, this.workspaceId, this.intl);

		if (data?.detail?.component === "builder" && data?.detail?.type === "SURVEY-EDIT") {
			const surveyId =  data?.detail?.path.match(SURVEY_EDIT_REGEX)?.[1];
			await this.uploadSurveyLogo(surveyId);
		}
	}

	@action
	_handleTabSwitch(data) {
		let surveyServiframeContent = document.querySelector('.survey-serv-iframe-wrapper');
		const activeTab = data?.detail?.activeTab;
		const surveyId = data?.detail?.surveyId;

		//After user published the survey, if we don't have view triggers permission it will be redirected to survey list page .
		if(!this.ableToViewCollectorTab) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			this.router.transitionTo('admin.surveys.index');
			return;
		}

		const isCollectorTab = activeTab === COLLECTOR;
		surveyServiframeContent?.classList?.[isCollectorTab ? 'add' : 'remove']?.('trigger-tab-view');
		this.args.handleTabSwitch?.(isCollectorTab, surveyId);

		//After publishing the survey, remove write access in the access config if the user has only create access.
		if (isCollectorTab && this.hasCreateSurveyOnlyAccess && this.surveyConfig['access'].includes('survey:write')) {
			const updatedAccessConfig = this.surveyConfig['access'].filter(access => access !== 'survey:write');
			this.surveyServService.updateSurveyRoleAccess(updatedAccessConfig);
		}
	}

	_handleBreadCrumb(data) {
		data.detail.path && this.args.setBreadCrumbSurveyName?.(data.detail.path[0]);
	}

	_handleCollectorFormSave(data) {
		this.args.handleCollectorFormSave(data);
	}

	_handleCollectorFormChange(data) {
		this.args.handleCollectorFormChange(false, data);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.surveyServService.unRegisterEventHandler(this.surveyPage);
	}
}

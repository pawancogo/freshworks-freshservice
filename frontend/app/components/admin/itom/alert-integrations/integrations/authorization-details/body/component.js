import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { AUTH_INPUT_TYPE, HTTP_DEBUG_LOGS_SUCCESS_STATUS_CODES } from 'freshservice/constants/ams/integration';
import { APP_NAME } from 'freshservice/constants/app-constants';
import { CUSTOM_SOURCE_TAGS, CUSTOM_SOURCE_NAMES } from 'freshservice/constants/ams/integration';
import translatePaths from 'freshservice/utils/translate-path-value';
import { SUPPORT_ARTICLE_LINKS } from 'freshservice/constants/ams/common';
import { getAttrForLink } from 'freshservice/utils/common';

export default class AuthorizationDetailsBodyComponent extends Component {

	appName = APP_NAME;
	customSourceTags = CUSTOM_SOURCE_TAGS;
	customSourceNames = CUSTOM_SOURCE_NAMES;
	alertsLinkClass = getAttrForLink('/a/alerts', 'alerts-link bold');
	servicesLinkClass = getAttrForLink('/a/services', 'services-link bold');
	knowMoreLink = getAttrForLink(SUPPORT_ARTICLE_LINKS.INTEGRATION, 'bold', true);

	@service intl;
	@service currentAccount;

	@tracked authType;

	@reads('args.integration') integration;
	@reads('integration.settings.auth_key') authToken;
	@reads('args.includeMonitorAlertsNotes') includeMonitorAlertsNotes;

	get showBanner() {
		return !this.args.isListPage || !this.integration.alerts || HTTP_DEBUG_LOGS_SUCCESS_STATUS_CODES.includes(this.args.integration.runningState);
	}

	get authInputTypeDDChoices() {
		translatePaths(AUTH_INPUT_TYPE, this.intl);
		return AUTH_INPUT_TYPE;
	}

	get isEmailAuthorization() {
		return this.authType === CUSTOM_SOURCE_NAMES.email.toLowerCase();
	}

	get isAuthHeader() {
		return !this.isEmailAuthorization && this.authType === 'header';
	}

	get authKey() {
		return `auth-key ${this.authToken}`;
	}

	get authHeaderLabelKey() {
		if (this.isEmailAuthorization) {
			return 'fs.ams.admin.alert_integration.manage.authorization_details.email';
		} else if (this.isAuthHeader) {
			return 'fs.ams.admin.alert_integration.manage.authorization_details.endpoint';
		} else {
			return 'fs.ams.admin.alert_integration.manage.authorization_details.query_params';
		}
	}

	get authorization() {
		const settings = this.integration.settings;
		let url = settings.url;

		if (!this.isAuthHeader) {
			url = `${url}?auth-key=${this.authToken}`;
		}

		return {
			content: this.isEmailAuthorization ? this.integration.email : url,
			email: this.integration.email,
			header: `Authorization: ${this.authKey}` // constant text, no need to translate
		};
	}

	get alertBanner() {
		let type = 'info';
		let icon = 'info-circle';

		const translationKey = this._getTranslationKey();
		let message = !this.includeMonitorAlertsNotes
			? this.intl.t(translationKey, { know_more_attr: this.knowMoreLink })
			: this.intl.t(translationKey, {
				know_more_attr: this.knowMoreLink,
				service_attr: this.servicesLinkClass,
				alert_attr: this.alertsLinkClass
			});

		if (HTTP_DEBUG_LOGS_SUCCESS_STATUS_CODES.includes(this.args.integration.runningState)) {
			type = 'error';
			icon = 'alert';
			message = this.intl.t(`fs.ams.admin.alert_integration.manage.authorization_details.state_msg.${this.args.integration.runningState}`, { learn_how_attr: this.learnHowLink });
		}

		return {
			type,
			icon,
			message
		};
	}

	get learnHowLink() {
		return getAttrForLink(this.integration.supportLink, 'bold', true);
	}

	_getTranslationKey() {
		const baseKey = 'fs.ams.admin.alert_integration.manage.authorization_details.banner';
		const isD42Enabled = this.currentAccount.isD42Enabled;

		if (this.isEmailAuthorization) {
			return this.includeMonitorAlertsNotes
				? `${baseKey}.email_receive_and_monitor${isD42Enabled ? '_newsignup' : ''}`
				: `${baseKey}.email_receive_only`;
		}

		return this.includeMonitorAlertsNotes
			? `${baseKey}.receive_info_monitor${isD42Enabled ? '_newsignup' : ''}`
			: `${baseKey}.receive_only`;
	}



	constructor() {
		super(...arguments);
		this.authType = this.integration.settings.auth_type;
	}
}

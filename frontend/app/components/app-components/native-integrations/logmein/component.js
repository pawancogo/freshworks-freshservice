import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task, timeout } from 'ember-concurrency';
import { action } from '@ember/object';

import TimeUtil from 'freshservice/utils/time-util';
import { APP_NAME, OPTIONS, URL_ENDPOINTS } from 'freshservice/constants/integrations/logmein'
import ENV from 'freshservice/config/environment';
import { LOGMEIN, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/common';
import { scrollToAccordionContainer } from 'freshservice/utils/common';

const TIMEOUT_INTERVAL = 60000;
const TICKET_MODULE_ID = 1;
export default class LogMeInRescueComponent extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;
	@service nativeIntegration;
	@service currentAccount;
	@service currentUser;
	@service v1Api;
	@service moment;

	@tracked logMeInConfig = null;
	@tracked techConsoleLink = null;
	@tracked relativeTimeFromCreated = null;
	@tracked errorMsg = this.intl.t('fs.errors.something_went_wrong');

	scrollToContainer = scrollToAccordionContainer;
	reqName = this.model.requester.name;
	configParamIds = {
		'ticket_id': this.model.stats.ticket_id,
		'account_id': this.currentAccount.id,
		'agent_id': this.currentUser.userId
	}
	detailTabElement = document.querySelector('#tab_details');
	canSendReply = this.currentUser.hasScopedAbilities(['reply_ticket'], this.model);

	sessionInstruction = `<hr /><b>${this.intl.t('fs.integrations.logmein.session_instruction')}</b><br />
		Pincode : {pincode}<br/><br/>${this.intl.t('fs.integrations.logmein.link_to_session')}<br />
		<a target="_blank" href="https://secure.logmeinrescue.com/Customer/Code.aspx?Code={pincode}">https://secure.logmeinrescue.com/Customer/Code.aspx?Code={pincode}</a><br /><br />
		<hr /><br />`;

	constructor() {
		super(...arguments);
		this.fetchLogMeInData.perform();
	}

	get model() {
		return this.args.model;
	}

	get fetchingCode() {
		return this.generatePinCode.isRunning;
	}

	get logmeinWidgetId() {
		return WIDGET_ID_BY_NAME[LOGMEIN];
	}

	//check response has OK text 
	isRespSuccess(response) {
		return response.indexOf('OK') >= 0;
	}

	//split response with a given param 
	splitParamResp(response, param) {
		return response.split(param)[1]?.slice(0, -1);
	}

	//assign error messages based on response text 
	handleErrorMsg(response) {
		let errorCode = 'errmsg';

		if (response.indexOf('INVALID_SECRETAUTHCODE') >= 0) {
			this.fetchAuthCode();
		} else if (response.indexOf('INVALIDSSOID') >= 0) {
			errorCode = 'errmsg_for_invalid_SSO';
		} else if (response.indexOf('INVALID') >= 0) {
			errorCode = 'errmsg_for_invalid_password';
		}

		this.errorMsg = this.intl.t(`fs.integrations.logmein.${errorCode}`);
	}

	// check app is installed and fetch LogMeIn Related config data
	@(task(function* () {
		try {
			let resources = yield this.nativeIntegration.getIntegratedResourcesData(APP_NAME, TICKET_MODULE_ID, this.model.id);
			this.logMeInConfig = resources.widget_data.app_info.configs;

			if (this.logMeInConfig.pinTime) {
				this.refreshGeneratedTime.perform();
			}

			yield this.fetchTechConsoleLink();
		} catch {
			this.errorMsg = this.intl.t('fs.errors.something_went_wrong');
		}

	}).drop()) fetchLogMeInData;

	@(task(function* () {
		try {
			if (this.logMeInConfig.authcode) {
				yield this.fetchPinCode();
			} else {
				yield this.fetchAuthCode();
			}
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) generatePinCode;

	//refresh generated pinCode time created from now
	@(task(function* () {
		if (ENV.environment === 'test') {
			return;
		}

		while (true) { 
			this.relativeTimeFromCreated = TimeUtil.getRelativeDateFromNow(this.logMeInConfig.pinTime, this.moment);
			yield timeout(TIMEOUT_INTERVAL); // 1min
		}
	}).restartable()) refreshGeneratedTime;

	async ssoIdProxyRequest(payloadData) {
		let payload = { ...payloadData };
		payload.rest_url = this.intl.formatMessage(payload.rest_url, {
			sso_id: this.logMeInConfig.ssoId,
			password: '{{password}}',
			company_id: this.logMeInConfig.company_id
		});

		let response = await this.nativeIntegration.proxyRequest(OPTIONS, payload);
		return response.text;
	}

	async fetchTechConsoleLink() {
		let response = await this.ssoIdProxyRequest(URL_ENDPOINTS.techConsole);

		if (this.isRespSuccess(response)) {
			this.techConsoleLink = this.splitParamResp(response, 'OK:');
		} else {
			this.handleErrorMsg(response);
		}
	}

	async fetchAuthCode() {
		let response = await this.ssoIdProxyRequest(URL_ENDPOINTS.generateAuthCode);

		if (this.isRespSuccess(response)) {
			let authCode = this.splitParamResp(response, 'AUTHCODE:');
			this.logMeInConfig = { ...this.logMeInConfig, authcode: authCode };

			let isUpdateAuthCode = await this.updateCode(URL_ENDPOINTS.updateAuthCode, {
				credentials: {
					authcode: authCode
				}
			});

			if (isUpdateAuthCode) {
				await this.fetchPinCode();
			}

		} else {
			this.handleErrorMsg(response);
		}
	}

	async fetchPinCode() {
		let payload = { ...URL_ENDPOINTS.generatePinCode };
		payload.rest_url = this.intl.formatMessage(payload.rest_url, {
			reqName: this.reqName,
			account: this.configParamIds.account_id,
			ticket: this.configParamIds.ticket_id,
			agent: this.configParamIds.agent_id,
			secret: this.logMeInConfig.secret,
			authcode: this.logMeInConfig.authcode
		});

		let response = await this.nativeIntegration.proxyRequest(OPTIONS, payload);
		response = response.text;

		if (this.isRespSuccess(response)) {
			let pinCode = this.splitParamResp(response, 'PINCODE:');
			this.logMeInConfig = {
				...this.logMeInConfig,
				pincode: pinCode,
				pinTime: new Date().toString()
			};

			let payload = {
				...this.configParamIds,
				logmein_session: JSON.stringify({
					agent_id: this.configParamIds.agent_id,
					secret: this.logMeInConfig.secret,
					pincode: this.logMeInConfig.pincode,
					pintime: this.logMeInConfig.pinTime
				})
			}
			let resp = await this.updateCode(URL_ENDPOINTS.updatePinCode, payload);
			if (resp.status === 'Success') {
				this.refreshGeneratedTime.perform();
				this.openReplyEditor();
			}

		}
		else {
			this.handleErrorMsg(response)
		}
	}

	async updateCode(urlEndpoint, payload = null) {
		let url = this.intl.formatMessage(urlEndpoint, { domain: this.v1Api.domain });
		let method = payload.credentials ? 'post' : 'put';
		let body = payload || {};
		return await this.fetch.request(url, { method, body }, true).then(res => res.json());
	}

	@action
	openReplyEditor() {
		if(this.canSendReply) {
			let msg = this.intl.formatMessage(this.sessionInstruction, { pincode: this.logMeInConfig.pincode });
			let params = {
				editorType: "reply",
				parentType: "logmein",
				dataHash: { data: msg },
				replaceOpenedEditor: true
			}
			this.args.showConversationEditor(params);
		}
	}
}

import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';

import { API_URLS } from 'freshservice/constants/admin/document-templates/esign-settings';
import { workspaceIdFromUrl } from 'freshservice/utils/document-template';

export default class AdminDocumentTemplatesListComponent extends Component {
	@service fetch;
	@service flashMessages;
	@service currentAccount;
	@service store;
	@service intl;

	@tracked analyticsChartInfo;
	@tracked workspace;

	constructor() {
		super(...arguments);
		this.workspace = this.currentAccount.isSingleWsMode ? this.store.peekAll('workspace').findBy('primary', true) : this.store.peekRecord('workspace', workspaceIdFromUrl());
		this.getAnalyticsData.perform();
	}

	get isNonMSPAccount(){
		return !this.currentAccount.hasFeature('msp_plugin');
	}

	get isSandbox(){
		return this.currentAccount.isSandbox || this.currentAccount.isImSandbox;
	}

	/**
	 * This method fetches the analytics data for the document templates to shown in an iframe
	 */
	@(task(function * () {
		yield this.fetch.request(API_URLS.GET_ANALYTICS_DATA_URL).then((response) => {
			this.analyticsChartInfo = response;
		}).catch(() => {
			this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
		})
	})) getAnalyticsData;
}

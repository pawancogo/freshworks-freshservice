import Controller from '@ember/controller';
import { inject as service } from "@ember/service";

import { keyResponder } from 'ember-keyboard';
import handleBetaFBWidgetChanges from 'freshservice/utils/beta-feedback-button-util';

@keyResponder
export default class ApplicationController extends Controller {
	@service currentAccount;
	@service router;
	@service fetch;

	get portalName() {
		return this.currentAccount.portalName
	}

	constructor() {
		super(...arguments);

		this.fetch.request(`bootstrap/version`).catch((e) => {
			console.log('Error while trying to fetch bootstrap/version', e);// eslint-disable-line no-console
		});

		this.router.on('routeDidChange', () => {
			handleBetaFBWidgetChanges();
		})
	}
}

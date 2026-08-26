import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { task } from 'ember-concurrency';

export default class PostIncidentReportTemplatesFormRoute extends Route {
	@service currentAccount;
	@service('module-fields') moduleFieldsService;

	get currentWorkspaceId() {
		return this.currentAccount.currentWorkspaceId;
	}

	/**
	 * Task to fetch ticket form fields.
	 */
	@(task(function* () {
		yield this.moduleFieldsService.fetchModuleFields.perform(
			MODULE_CONFIG.module,
			null,
			this.currentWorkspaceId
		);
	}).restartable())
	getTicketFormFields;

	/**
	 * Method to get form promises.
	 * Returns an array with import froala and ticket fields fetch promises.
	 */
	getFormPromises() {
		return [import('froala-editor'), this.getTicketFormFields.perform()];
	}
}

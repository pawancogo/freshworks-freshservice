import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { URLS } from 'freshservice/constants/ticket';
import { tracked } from '@glimmer/tracking';

export default class AdminModuleWorkspacesEditPublishComponent extends Component {
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service fetch;
	@service flashMessages;
	@tracked wsVisibleToCustomer = false;

	constructor() {
		super(...arguments);
			this.getTicketFields.perform();
		}

	@(task(function*() {
		try {
			const allFieldsResponse = yield this.fetch.request(URLS.TICKET_FORM_FIELDS, {}, true);
			const allFields = yield allFieldsResponse.json();
			let workspaceField = allFields.ticket_fields.filter((field)=>{ return field.name == 'workspace_id'});
			if(workspaceField.length > 0) {
				this.wsVisibleToCustomer = workspaceField[0].displayed_to_customers;
			}
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) getTicketFields;

	totalActiveWorkspace = this.currentUser.getPrivilegedWorkspaces('view_admin', false, false);
}

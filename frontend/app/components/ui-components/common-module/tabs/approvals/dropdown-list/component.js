import Component from '@glimmer/component';

import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';
import { inject as service } from '@ember/service';

import { API_URLS } from 'freshservice/constants/common/approvals';

const TOASTR_TIMEOUT = 30000;

export default class EntityDetailsApprovalsCABCreateComponent extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;

	get showServiceOwners() {
		return this.args.serviceOwners.length;
	}

    get isModernPage() {
        return window.mode === 'modern-ui';
    }

	@(task(function* () {
		const fetchServiceMembersUrl = this.intl.formatMessage(API_URLS.OWNERS_FETCH_URL, { moduleName: pluralize(this.args.moduleName), changeId: this.args.model.displayId })

		yield this.fetch.request(fetchServiceMembersUrl).then((resp) => {
			let serviceOwners  = resp.approval_agents.map(agent => ({ ...agent, selected: !agent.selected }));
			this.args.updateServiceOwners(serviceOwners);
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
		});
	}).drop()) fetchServiceMembers;

	@action
	closeApprovalDropdown() {
		this.fetchServiceMembers.cancelAll();
	}
}

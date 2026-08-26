import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

export default class AgentsComponent extends Component {
	@service intl;
	@service fetch;

	@tracked users = [];

	get role() {
		return this.args.role;
	}

	get title() {
		return `${this.intl.t('fs.common.agents')} (${this.role.userCount})`;
	}

	constructor() {
		super(...arguments);
		this.loadAllAgents.perform();
	}

	@action
	closeModal() {
		this.args.showRoleAgentsModal = false;
	}

	@task(function* () {
		let fetchedUsers = [];
		let pageNumber = 1;

		while (true) {
			const agents = yield this.fetch.request(`roles/${this.role.id}/agents?page=${pageNumber}`, {}, false);

			if (agents.users.length === 0) {
				break;
			}

			fetchedUsers.push(...agents.users);
			pageNumber++;
		}

		this.users = fetchedUsers;
	}).drop()
	loadAllAgents;
}

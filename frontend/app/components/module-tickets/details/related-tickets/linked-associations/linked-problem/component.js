import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { pluralize } from 'ember-inflector';
import { task } from 'ember-concurrency';

import { generateAssociationsConfig, generateAssociationsPermissions } from 'freshservice/constants/tickets/associations';

const PROBLEM_CONFIG_SUB_MODULE = 'problem';

export default class ModulesTicketDetailsRelatedTicketsLinkedProblemComponent extends Component {
	@service intl;
	@service moment;
	@service currentUser;
	@service currentAccount;
	@service('project') projectService;
	@service store;
	@service fetch;

	@reads('fetchAssociatedItems.isRunning') isRunning;
	@reads('fetchAssociatedItems.lastSuccessful.value') fetchedItems;

	constructor() {
		super(...arguments);
		this.fetchAssociatedItems.perform();
	}

	get problemConfig() {
		const associationConfigs =  generateAssociationsConfig({
			intl: this.intl,
			parentModel: this.args.ticketModel,
			permissions: this.associationPermissions,
			moment: this.moment,
			currentAccount: this.currentAccount,
			currentUser: this.currentUser,
			projectService: this.projectService
		});
		const problemConfig = associationConfigs.find(config => config.subModuleName === PROBLEM_CONFIG_SUB_MODULE );
		// showDeleteBtn is set to false, as delete action is not required for linked problem
		problemConfig.showDeleteBtn = false;
		return problemConfig
	}

	get associationPermissions() {
		return generateAssociationsPermissions({
			parentModel: this.args.ticketModel,
			currentAccount: this.currentAccount,
			currentUser: this.currentUser,
			projectService: this.projectService
		});
	}

	@(task(function* () {
		let subModuleNameUrl = pluralize(this.problemConfig.subModuleName);
		let url = `${pluralize(this.problemConfig.moduleName)}/${this.args.ticketModel.id}/${subModuleNameUrl}`;
		let associatedItems = yield this.fetch.request(url, { method: 'GET' });

		if (associatedItems && associatedItems[subModuleNameUrl]?.length) {
			this.problemConfig.processData(associatedItems);
			this.store.pushPayload(associatedItems);

			let items = associatedItems[subModuleNameUrl].map((data) => {
				return this.store.peekRecord(this.problemConfig.subModuleName, data.id);
			});

			return items
		}
		return [];
	}).drop()) fetchAssociatedItems;
}

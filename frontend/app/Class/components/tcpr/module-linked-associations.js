import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { isPresent } from '@ember/utils';
import { assert } from '@ember/debug';
import { reads } from 'macro-decorators';
import { pluralize } from 'ember-inflector';
import { task } from 'ember-concurrency';

import { generateAssociationsConfig, generateAssociationsPermissions } from 'freshservice/constants/common/freddy-suggestions/suggestions';

/**
 * This component is used to list all the associated linked modules for the passed TCPR model
 */
export default class LinkedModuleComponent extends Component {
	associatedModuleAction = null;
	moduleName = null;

	@service intl;
	@service moment;
	@service currentUser;
	@service currentAccount;
	@service('project') projectService;
	@service store;
	@service fetch;

	@reads('args.model') model;
	@reads('fetchAssociatedItems.isRunning') isRunning;
	@reads('fetchAssociatedItems.lastSuccessful.value') associatedItems;

	get modelName() {
		return this.model.constructor.modelName;
	}

	constructor(options, ...args) {
		// Assert mandatory params
		assert(
			'moduleName is required',
			isPresent(options.moduleName)
		);
		assert(
			'associatedModuleAction specific for the each linked module is required',
			isPresent(options.associatedModuleAction)
		);
		super(...args);
		assert(
			'model is required',
			this.model
		);
		this.associatedModuleAction = options.associatedModuleAction;
		this.moduleName = options.moduleName;
	}

	get moduleConfig() {
		const associationConfigs =  generateAssociationsConfig[this.modelName]?.({
			intl: this.intl,
			parentModel: this.model,
			permissions: this.associationPermissions,
			moment: this.moment,
			currentAccount: this.currentAccount,
			currentUser: this.currentUser,
			projectService: this.projectService
		});
		const moduleConfig = { ...associationConfigs.find(config => config.subModuleName === this.moduleName ) };
		moduleConfig.showDeleteBtn = false;
		return moduleConfig
	}

	get associationPermissions() {
		return generateAssociationsPermissions[this.modelName]?.({
			parentModel: this.model,
			currentAccount: this.currentAccount,
			currentUser: this.currentUser,
			projectService: this.projectService
		});
	}

	/**
	 * Used to fetch the associated linked module with the passed parent model
	 */
	@(task(function* () {
		let subModuleNameUrl = pluralize(this.moduleConfig.subModuleName);
		let associatedItems = yield this.model[this.associatedModuleAction]?.();
		let items = [];

		if (associatedItems && associatedItems[subModuleNameUrl]?.length) {
			this.moduleConfig.processData(associatedItems);
			this.store.pushPayload(associatedItems);

			items = associatedItems[subModuleNameUrl].map((data) => {
				return this.store.peekRecord(this.moduleConfig.subModuleName, data.id);
			});
		}

		return items;
	}).drop()) fetchAssociatedItems;
}

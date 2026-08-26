
// Ember imports
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { camelize } from '@ember/string';

// Utils
import { getCleanJSON, getRecordJsonWithoutHasMany } from 'freshservice/utils/common';	
import { handleMoveWorkspaceSuccess, handleMoveErrors } from 'freshservice/utils/workspaces-utils';

// Constants
import { MOVE_FORM_PREFIX } from 'freshservice/constants/business-rule-executor';
import { MODULE_CONSTANTS_MAP } from 'freshservice/constants/business-rule-constants';

export default class UiComponentsCommonModuleMoveWorkspaceComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service flashMessages;
	@tracked showDeleteConfirmModal = false;

	constructor() {
		super(...arguments);
		this.module_constants = {...MODULE_CONSTANTS_MAP};
	}

	title = this.intl.t(this.args.moveTitle, {module: this.intl.t(`fs.modules.${this.moduleConfig.module}`)});
	infoMsg = this.intl.t(this.args.moveInfoMsg, {module: this.intl.t(`fs.modules.${this.moduleConfig.module}`)});

	get modelJSON() {
		if (!this.args.model) {
			return {};
		}
		return getRecordJsonWithoutHasMany(this.args.config.module, this.args.model);
	}

	// Move form model
	mfModel =  this.store.createRecord(this.args.config.module, this.modelJSON);
	currentEntity = getCleanJSON(this.args.model);


	get moduleConfig() {
		return this.args.config;
	}

	get selectedIds() {
		return this.args.selectedEntities.map((entity) => entity.displayId);
	}
	
	@action
	closeModal() {
		this.args.updateModal?.(`move${this.moduleConfig.moduleCapitalized}Modal`, false);
	}

	moveSuccessCallback(response) {
		const failedEntityIds = (errorResponse) => {
			return errorResponse?.reduce((acc, item) => {
				acc = acc.concat(item.ids);
				return acc;
			}, []);
		}
		handleMoveWorkspaceSuccess(response, {
			intl: this.intl,
			flashMessages: this.flashMessages,
			isTicketModule: this.args.config.module === 'ticket',
			isSingleAction: this.selectedIds.length === 1,
			args: this.args,
			translatedCapitalizedModuleName: this.intl.t(`fs.modules.${this.args.config.moduleCapitalized}`),
			translatedCapitalizedModulePlural: this.intl.t(`fs.modules.${this.args.config.modulePluralCapitalized}`),
			failedEntityIdsFn: failedEntityIds.bind(this),
			closeModal: () => this.closeModal(),
			isFromAlterWorkspace: true
    });
	}

	@(task(function* () {
		const generatePayload = () => {
			let result = {};
			let config = this.module_constants[this.moduleConfig.module];
			config.supportedFieldsForMoveForm.forEach((field) => {
				let value = this.mfModel[camelize(`${MOVE_FORM_PREFIX}_${field}`)];
				if (value === undefined) {
					value = null
				} else {
					value = Number(value); // Server expects values to be integer
				}
				field = config.payloadFieldMapping?.[field] || field;
				result[field] = value;
			});
			return result;
		}

		let payload = generatePayload();
		const module = this.moduleConfig.module;
		let url = `${module}s/${this.mfModel.displayId || this.selectedIds[0]}/move_workspace`;
		if (this.args.isBulk && this.selectedIds.length > 1) {
			// To do - identify why this inconsitency exists in server side
			const ENDPOINT_MAP = {
				ticket: 'move_workspace',
				change: 'move-workspace',
				problem: 'move-workspace'
			}
			const ID_MAP = {
				ticket: this.selectedIds.join(','),
				change: this.selectedIds,
				problem: this.selectedIds
			}
			payload.ids = ID_MAP[module];
			url = `${module}s/${ENDPOINT_MAP[module]}`;
		}

		yield this.fetch.request(url, {
			method: 'PUT',
			body: payload
		}, null, this.args.config?.microserviceModule).then((response) => {
			this.moveSuccessCallback(response);
		}).catch((e) => {
			handleMoveErrors.call(this, e, {
				flashMessages: this.flashMessages,
				intl: this.intl,
				moduleConfig: this.moduleConfig
			});
		});
	})).drop() submitMoveForm;

	@action
	handleSubmit() {
		this.submitMoveForm.perform();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		// Unload the temporary record to prevent memory leaks
		this.mfModel.unloadRecord();
	}
}

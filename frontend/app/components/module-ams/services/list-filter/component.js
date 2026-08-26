import Component from '@glimmer/component';
import EmberObject from '@ember/object';
import { isEmpty } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { run } from '@ember/runloop';
import { A } from '@ember/array';

import { inject as service } from '@ember/service';
import { action, computed, set } from '@ember/object';
import { camelize, decamelize } from '@ember/string';
import { task } from 'ember-concurrency';
import TimeUtil from 'freshservice/utils/time-util';

import translatePaths from 'freshservice/utils/translate-path-value';
import { ALL_WORKSPACES_OPTION } from 'freshservice/constants/common/form-field-configs/default'
import fieldsBuilder from 'freshservice/utils/fields-builder';
import { dateFieldConfig } from 'freshservice/constants/common/form-callbacks/list';

import {
	SERVICE_FILTER_FORM,
	SERVICE_FILTER_FIELDS_MAP,
	SERVICE_FILTER_ALLOWED_FIELDS,
	SERVICE_FILTER_ADDITIONAL_FIELDS,
	CONDITION_HASH_FOR_FILTER_FIELDS
} from 'freshservice/constants/services/filter-form';
import { deepCloneNestedObject } from 'freshservice/utils/common';

export default class ModuleAmsServicesListFilterComponent extends Component {
	@service intl;
	@service store;
	@service moment;
	@service currentUser;
	@service currentAccount;
	@service('agents-groups') agentsGroupsService;
	@service('services') servicesService;
	@service('locations') locationsService;

	@tracked formSchema = SERVICE_FILTER_FORM(this.intl);
	@tracked fieldsChanged = false;
	@tracked selectedView = this.args.selectedView;
	@tracked modelParams = this.args.modelParams;
	@tracked reset;

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	get allWorkspace() {
		translatePaths(ALL_WORKSPACES_OPTION, this.intl);
		return ALL_WORKSPACES_OPTION;
	}

	@computed('modelParams', 'selectedView', 'selectedView.queryHash', 'reset')
	get modelSchema() {

		let queryHash = deepCloneNestedObject(this.selectedView?.queryHash || {});
		let newQueryHash = {};

		queryHash.forEach?.((field) => {
			const fieldName = camelize(field.condition);
			if(fieldName === 'agentId' || fieldName === 'groupId'){
				newQueryHash[fieldName] = field.value?.map( id => id+'') || [];	
			} else if(fieldName === 'createdAt' || fieldName === 'updatedAt') {
				if(typeof field.value === 'object') {
					const customDateFieldName = `${fieldName}TimePeriod`;
					newQueryHash[fieldName] = decamelize(customDateFieldName);
					newQueryHash[customDateFieldName] = {
						from: this.moment.moment(field.value.from).locale('en').toISOString(),
						to: this.moment.moment(field.value.to).locale('en').toISOString()
					}
				} else {
					newQueryHash[fieldName] = field.value;
				}
			} else {
				newQueryHash[fieldName] = field.value;
			}
		});

		if(this.currentAccount.isMultiWorkspaceMode) {
			if(!newQueryHash.workspaceId) {
				newQueryHash.workspaceId = ['-1']
			}
		}

		// as validations are used, depending on ember object
		return EmberObject.extend(newQueryHash).create(
			getOwner(this).ownerInjection()
		);
	}

	get isValidWSFilter() {
		return !(this.modelSchema.workspaceId || []).includes('-1');
	}

    get applyCtaText() {
        return this.isModernPage ? this.intl.t('fs.form.button.apply') : this.intl.t("fs.common.module_views.apply");
    }

	@computed('selectedView.queryHash')
	get isQueryHashDirty() {
		return 'queryHash' in this.selectedView.changedAttributes();
	}

	@(task(function* () {
		let workspaceAll = null, workspaceIds = null;
		if(this.currentAccount.isMultiWorkspaceMode){
			workspaceAll = this.currentUser.getPrivilegedWorkspaces('manage_ci');
			workspaceIds = this.isValidWSFilter ? this.modelSchema.workspaceId : workspaceAll.map(({ id }) => +id);
			workspaceAll = [ this.allWorkspace, ...workspaceAll ];
		}
		const serviceTypes = yield this.servicesService.getServiceTypes.perform();
		const serviceAsset = yield this.servicesService.getServiceAsset.perform();
		let fieldsHeaders = yield this.servicesService.getServiceTypeFields.perform(serviceAsset.id);
		const allowedFields = [];
	
		fieldsHeaders.forEach((header) => {
			header.fields.forEach((field) => {
				const fieldNameCamelized = camelize(field.name);

				if (SERVICE_FILTER_ALLOWED_FIELDS.includes(fieldNameCamelized)) {
					const clonedField = deepCloneNestedObject(field);
					clonedField.name = fieldNameCamelized;
					allowedFields.push(clonedField);
				}
			});
		});
		let additionalFields = SERVICE_FILTER_ADDITIONAL_FIELDS(this.intl);
		if(!this.currentAccount.isMultiWorkspaceMode ) {
			additionalFields = additionalFields.filter(field => field.name !== 'workspaceId');
		}
		allowedFields.push(...additionalFields);

		const fieldBuilderCallBack = (fields, intl, fieldMap, currentAccount, currentUser) => {

			const fieldsBuild = fields.reduce((result, field) => {
				
				switch (field.name) {
					case 'workspaceId':
						field.choices = workspaceAll.map(({ id, name, workspaceLogo, preferences }) => ({ id, value: name, name, workspaceLogo, preferences}));
						break;
					case 'assetTypeId':
						field.choices = serviceTypes.map(({ id, name }) => ({ id, value: name}));
						break;
					case 'impact':
						field.choices = field.choices.map(({ label, value }) => ({ id: value, value: label }));
						break;
					case 'groupId':
						field.choices = this.getGroupsChoices(workspaceIds)
						break;
					case 'agentId': {
						const groupIds = this.modelSchema['groupId'];
						field.choices = this.getAgentsChoices(groupIds, workspaceIds);
						break
					}
				}

				const fieldConst = A(this.formSchema.fields).findBy('name', field.name);
				const fieldType = SERVICE_FILTER_FIELDS_MAP[field.name];
				let fieldBuild = fieldMap[fieldType](field, intl, fieldConst, currentAccount);

				if(field.name === 'createdAt' || field.name === 'updatedAt') {
					fieldBuild = dateFieldConfig(fieldBuild, currentUser, intl);
				}

				result[SERVICE_FILTER_ALLOWED_FIELDS.indexOf(field.name)] = {
					...fieldBuild,
					...fieldConst,
					...{ required: false },
				};

				return result;
			}, Array(SERVICE_FILTER_ALLOWED_FIELDS.length));

			return fieldsBuild;
		}
	
		const generalFieldResult = fieldsBuilder(
			allowedFields,
			this.intl,
			this.currentAccount,
			this.currentUser,
			this.agentsGroupsService,
			this.locationsService,
			fieldBuilderCallBack
		);

		this.formSchema.fields = generalFieldResult.fields;

	}).restartable())
	loadFilterFields;

	// Begin
	@task(function* () {
		yield this.agentsGroupsService.taskInstance.then(() => true);

		yield this.loadFilterFields.perform();
	})
	initTask;

	getIndexQueryModel(model) {
		let queryHash = {};
		let fieldsHash = SERVICE_FILTER_ALLOWED_FIELDS;

		fieldsHash.forEach((fieldName) => {

			if((fieldName in model) && typeof model[fieldName] !== 'undefined' && !isEmpty(model[fieldName])) {
				if(fieldName === 'createdAt' || fieldName === 'updatedAt') {
					const customDateFieldName = `${fieldName}TimePeriod`;
					const isCustomDate =  camelize(model[fieldName]) === customDateFieldName;

					if(isCustomDate) {
						const customDate = model[customDateFieldName];
						const toDateEOD = this.moment.moment(customDate.to).endOf('day').locale('en').toISOString();
						queryHash[fieldName] = {
							from: TimeUtil.getISOFormat({ date: customDate.from, momentService: this.moment }),
							to: TimeUtil.getISOFormat({ date: toDateEOD, momentService: this.moment }),
						};
						return;
					}
				} else if(fieldName === 'workspaceId' && model[fieldName][0] === '-1'){
					return;
				}

				queryHash[fieldName] = model[fieldName];
			}
		});

		return queryHash;
	}

	viewHashGenerator(model) {
		let key;
		const queryHash = [];
		const hash = CONDITION_HASH_FOR_FILTER_FIELDS;

		for (key in model) {
			let value = model[key];
			if (!isEmpty(value)) {
				if (key in hash) {
					const fieldHash = hash[key];
					if(fieldHash.dataType === 'int'){
						value = value.map?.((val) => +val) || [+value];
					}
					queryHash.push({ value, condition: fieldHash.condition, operator: fieldHash.operator });
				}
			}
		}

		return queryHash;
	}

	getAgentsForGroupIds(groupIds) {
		let choices = [];
		if(groupIds?.length) {
			const agentIds = [];

			choices = groupIds.reduce((acc, gid) => {
				const agentsChoices =  this.agentsGroupsService.getMappedAgentsByGroup(gid+'')?.filter(agent => {
					const isNotExist = agentIds.indexOf(agent.id) === -1;
					isNotExist && agentIds.push(agent.id);
					return isNotExist && !agent.deleted;
				}) || [];
				acc.push(...agentsChoices);
				return acc;
			}, choices);

		} else {
			choices = this.agentsGroupsService.getMappedAllActiveAgents();
		}
		return choices;
	}

	getGroupsChoices(workspaceId) {
		if(this.currentAccount.isMultiWorkspaceMode && workspaceId) {
			return this.agentsGroupsService.getMappedAllGroupsByWorkspace(+workspaceId);
		} else {
			return this.agentsGroupsService.getMappedAllGroups();
		}
	}

	loadWorkspaceGroupsChoices(newWorkspaceId) {
		const workspaceId = this.isValidWSFilter ? this.modelSchema.workspaceId : newWorkspaceId;
		this.formSchema.fields.some((field) => {
			const isGroupIdField = field.name === 'groupId';
			if (isGroupIdField) {
				workspaceId && set(this.modelSchema, field.name, null);
				set(field, 'getChoices', this.getGroupsChoices(workspaceId));
			}
			return isGroupIdField;
		});
	}

	getAgentsChoices(groupIds, workspaceId) {
		let choices = [];
		const isWsIdExist = workspaceId;

		//If Ws is selected
		if(isWsIdExist) {
			choices = this.agentsGroupsService.getMappedAllAgentsByWorkspace(+workspaceId, true)
							?.filter(agent => !agent.deleted);
		}

		// If group is selected
		if(groupIds?.length) {
			choices = this.getAgentsForGroupIds(groupIds);
		}

		//If none selected
		if(!groupIds?.length && !isWsIdExist){
			choices = this.agentsGroupsService.getMappedAllActiveAgents();
		}
		return choices;
	}
	
	loadAgentsChoices(newGroupId, newWorkspaceId) {
		const groupIds = this.modelSchema.groupId || newGroupId;
		const workspaceId = this.isValidWSFilter ? this.modelSchema.workspaceId : newWorkspaceId;
		this.formSchema.fields.some((field) => {
			const isAgentIdField = field.name === 'agentId';
			if (isAgentIdField) {
				if(newGroupId) {
					set(this.modelSchema, field.name, null);
				}
				set(field, 'getChoices', this.getAgentsChoices(groupIds, workspaceId));
			}
			return isAgentIdField;
		});
	}

	@action
	didInsert() {
		this.initTask.perform();
	}

	@action
	onViewChange() {
		this.fieldsChanged = false;
	}

	@action
	onUpdate(model, property, value) {
		set(model, property, value);
	}

	@action
	onFieldChange(model, fieldName, value) {
		this.fieldsChanged = true;
		if(fieldName === 'groupId'){
			run.next(() => {
				this.loadAgentsChoices(value, null);
			});
		} else if (fieldName === 'workspaceId') {
			run.next(() => {
				const wsId = value !== '-1' ? value : null;
				this.loadWorkspaceGroupsChoices(+wsId);
				this.loadAgentsChoices(null, +wsId);
			});
		}
	}

	@action
	applyQueries() {
		const arrayQueries = this.viewHashGenerator(this.getIndexQueryModel(this.modelSchema));
		this.selectedView.queryHash = arrayQueries?.length ? arrayQueries : null;
		// transition to route from parent component, to fetch new module entity data
		this.args.callback?.(this.selectedView.queryHash);
		this.fieldsChanged = false;
	}

	@action
	discardViewChanges() {
		this.selectedView.queryHash = null;
		this.servicesService.pageParamsPref = {};
		// transition to route from parent component, to fetch new module entity data
		this.args.callback?.(this.selectedView.queryHash);
		this.fieldsChanged = false;
		this.reset = !this.reset;
	}

	@action
	handlePageFocus() {
		if(document.activeElement.classList.contains('view-query-form-indicator-bottom')) {
			document.querySelector('.module-view-query-form-submit')?.focus();
		}
	}
}

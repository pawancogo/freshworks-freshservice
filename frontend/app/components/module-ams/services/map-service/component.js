import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { set, action } from '@ember/object';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { alias } from 'macro-decorators';
import { SERVICE_MAPPING_TYPE } from 'freshservice/constants/services/common';
import { validateRegex } from 'freshservice/utils/common';
import { ITILDESK_AMS_NAMESPACE } from 'freshservice/constants/ams/common';

const FILTER_DEBOUNCE_MS = 350;

export default class ModuleAmsMapService extends Component {

	@service store;
	@service intl;
	@service flashMessages;
	@service workspaces;
	@service currentAccount;
	@service('agents-groups') agentsGroups;
	@service('alert-integration') integrationService;
	@service('services') servicesService;

	@tracked selectedService = null;
	@tracked isSingleService = true;
	@tracked showAgentGroupDetails = false;
	@tracked payloadValue = A([]);
	@tracked multipleError = {};
	@tracked regexValue = '';
	@tracked payloadLabels = null;
	@tracked createMode = false;
	@tracked selectedWorkspace = null;
	@tracked selectedGroup = null;
	@tracked selectedAgent = null;
	@tracked isChanged = false;

	@tracked isFormValid = true;

	@alias('args.integration.assetMappingSettings') assetMappings;

	get isAgentsGroupsFetchPending() {
		return this.agentsGroups.isRunning;
	}

	get isInvalid() {
		if(this.createMode)
			return false;
		else if(this.isSingleService) {
			return (this.assetMappings?.asset_id == this.selectedService?.id) || this.searchServices.isRunning;
		}
		else {
			return ((this.assetMappings?.source || undefined) == this.payloadValue[0] && (this.assetMappings?.regex || '') == this.regexValue);
		}
	}

	get canManageAsset() {
		return this.servicesService.canManageAsset();
	}

	get labelText() {
		if(this.isChanged) {
			if(this.createMode) {
				return this.intl.t('fs.services.create_form.name_placeholder');
			}
			else {
				return (this.args.isPotentialMap) ? this.intl.t('fs.services.potential_services.merge_service') : this.intl.t('fs.services.integration_map.service_name');

			}
		}
		else {
			return this.intl.t('fs.services.potential_services.select_or_define');
		}
	}

	@(task(function* (term) {

		if(term.length < 2) return [];

		yield(FILTER_DEBOUNCE_MS);
		let queryParams = { module_name: ITILDESK_AMS_NAMESPACE, reqType: 'associations' }
		const response = yield this.store
			.query('service', {
				search: term,
				...queryParams
			});

		let servicesList = response.toArray();
		if(this.selectedService?.id) {
			servicesList = servicesList.filter(service => service.id !== this.selectedService.id);
		}
		return [
			{
				default: true,
				name: term
			},
			...servicesList?.map(service => this.getServiceInfo(service))
		];
	}).restartable()) searchServices;

	@(task(function* () {
		let modelSchema = this.store.createRecord('service');
		const serviceAsset = yield this.servicesService.getServiceAsset.perform();
		modelSchema.name = this.selectedService.name;
		modelSchema.assetTypeId = serviceAsset.id;
		modelSchema.fromPotentialServices = true;

		if(this.currentAccount.isMultiWorkspaceMode ) {
			if(this.selectedWorkspace?.id) {
				modelSchema.workspaceId = this.selectedWorkspace?.id;
				this.isFormValid = true;
			} else {
				this.isFormValid = false;
				return false;
			}
		}
		if(this.selectedGroup?.id) {
			modelSchema.groupId = this.selectedGroup.id;
		}
		if(this.selectedAgent?.id) {
			modelSchema.agentId = this.selectedAgent.id;
		}
		modelSchema.save().then((service) => {
			this.selectedService = service;
			this.executeSave();
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		})
	}).restartable()) createService;

	@(task(function* () {
		yield this.agentsGroups.taskInstance;
		const service = this.args.integration?.service;
		if(service?.get('id')) {
			this.isChanged = true;
			this.selectedService = {
				...this.getServiceInfo(service)
			};
			//Set default selected values
			this.selectedAgent = this.agentsGroups.getAgent(service.get('agentId'));
			this.selectedGroup = this.agentsGroups.getGroup(service.get('groupId'));
			if(this.currentAccount.isMultiWorkspaceMode  && service?.get('workspaceId')) {
				this.selectedWorkspace = this.store.peekRecord('workspace', service.get('workspaceId'));
			}
			this.showAgentGroupDetails = true;
		}
		if(this.assetMappings?.type === SERVICE_MAPPING_TYPE.REGEX_MAPPING) {
			this.payloadValue = this.assetMappings?.source ? [this.assetMappings?.source] : [];
			this.regexValue = this.assetMappings?.regex;
			this.isSingleService = false;
			this.setPayloadLabels();
		}
		this.multipleError = {
			regex: false,
			payload: false
		}
	}).restartable()) initTask;

	getServiceInfo(service) {
		return {
			id: service.get('id'),
			name: service.get('name'),
			assetRefId: service.get('assetRefId'),
			agentId: service.get('agentId'),
			groupId: service.get('groupId'),
			workspaceId: service.get('workspaceId')
		}
	}

	setPayloadLabels() {
		if(!this.payloadLabels) {
			this.integrationService.getIntegrationById.perform(this.args.integration.id)
				.then(result => {
					this.payloadLabels = result.email ? A(['subject', 'message']) : Object.keys(result.payloadLabels);
				})
				.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				});
		}
	}


	@action
	executeSave() {
		if(this.args.isPotentialMap) {
			this.args.assetCandidate.approve({
				service_id: +this.selectedService?.assetRefId
			}).then(() => {
				this.flashMessages.success(
					this.intl.t(
						this.createMode
						? 'fs.services.potential_services.approved_services.create_success_msg'
						: 'fs.services.potential_services.approved_services.merge_success_msg'
					)
				);
				this.args.closeServiceModal();
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
		}
		else {
			if(this.isSingleService) {
				set(this.args.integration, 'assetMappingSettings', {
					type: SERVICE_MAPPING_TYPE.DEFAULT_MAPPING,
					asset_id: this.selectedService?.id,
					asset_ref_id: this.selectedService?.assetRefId,
					module_name: 'services'
				});
				this.flashMessages.success(this.intl.t('fs.services.status_texts.association_successful'));
			}
			else {
				set(this.multipleError, 'payload', this.payloadValue.length === 0);
				set(this.multipleError, 'regex', !validateRegex(this.regexValue));
				if(this.multipleError.payload || this.multipleError.regex) {
					return;
				}
				set(this.args.integration, 'assetMappingSettings', {
					type: SERVICE_MAPPING_TYPE.REGEX_MAPPING,
					regex: this.regexValue,
					source: this.payloadValue?.[0],
					module_name: 'services'
				});
			}
			this.args.integration.save().then(() => {
				if(this.assetMappings?.type === SERVICE_MAPPING_TYPE.REGEX_MAPPING) {
					set(this.args, 'integration.service', null);
					this.flashMessages.success(this.intl.t('fs.services.alert_configurations.multiple_services_success'));
				}
				this.args.closeServiceModal();
			});
		}
	}

	@action
	onChangeService(item) {
		this.selectedService = item;
		this.createMode = !!item.default;
		if(!this.isChanged) {
			this.isChanged = true;
		}
		if(this.createMode) {
			set(item, 'default', null);
			this.selectedAgent = null;
			this.selectedGroup = null;
			this.selectedWorkspace = null;
		}
		else {
			this.selectedAgent = this.agentsGroups.getAgent(item.agentId);
			this.selectedGroup = this.agentsGroups.getGroup(item.groupId);
			if(this.currentAccount.isMultiWorkspaceMode && item?.workspaceId) {
				this.selectedWorkspace = this.store.peekRecord('workspace', item.workspaceId);
			}
		}
		this.showAgentGroupDetails = true;
	}

	@action
	saveServiceMap() {
		if(this.createMode && this.isSingleService) {
			this.createService.perform();
		}
		else{
			this.executeSave();
		}
	}

	@action
	mapSingleService(value) {
		this.isSingleService = value;
		if(!value) {
			this.setPayloadLabels();
		}
	}

	@action
	updatePayload(value) {
		this.payloadValue = value;
	}

	@action
	updateRegex(value) {
		this.regexValue = value
	}

	@action
	onUpdateServiceFields(workspace, group, agent) {
		this.isFormValid = !!workspace?.id;
		this.selectedWorkspace = workspace;
		this.selectedAgent = agent;
		this.selectedGroup = group;
	}
}

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { A } from '@ember/array';
import { task } from 'ember-concurrency';

import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';
import { createSelectAllRecord, clearSelectAllRecord } from 'freshservice/utils/modules/status-page/common';
import { getServices } from 'freshservice/utils/modules/status-page/service-group';
import { D42_API_ENDPOINTS } from 'freshservice/constants/d42';

export default class AdminStatusPageServiceGroupListComponent extends Component {


	@service store;
	@service currentAccount;
	@service fetch;
	@service intl;
	@service workspaces;

	@tracked stateModel = {};
	@tracked selectAllModel = null;
	@tracked shouldShowSelectAll = true;

	get workspacesMap() {
		// Only show workspace logos if cross-workspace feature is enabled
		if (!this.isCrossWorkspaceServiceEnabled || !this.currentAccount.isMultiWorkspaceMode) {
			return null;
		}
		
		const map = new Map();
		this.workspaces.activeWorkspaces.forEach(ws => {
			map.set(Number(ws.id), ws);
		});
		return map;
	}

	get isCrossWorkspaceServiceEnabled() {
		return this.currentAccount.hasTempFeature('itom_sp_xws_svccfg');
	}

	get areServicesLoaded() {
		// If showStatus is true, no need to wait for service loading
		if (this.args.showStatus) {
			return true;
		}
		// If loadServices is false, services are not being loaded
		if (!this.args.loadServices) {
			return true;
		}
		// Wait for the task to complete
		return this.loadAssetServices.lastPerformed && !this.loadAssetServices.lastPerformed.isRunning;
	}

	get serviceErrorMessage() {
		return this.args.serviceValidation.errors[0].message;
	}

	get showError() {
		return this.args.showError && !this.selectedServices?.length;
	}

	get isItamEnabled() {
		return this.currentAccount.hasTempFeature('itam_powered_from_device42');
	}

	get isSelected() {
		return this.selectedServices?.firstObject?.id && (this.selectedServices?.firstObject?.id === this.selectAllModel?.id);
	}

	get isPartial() {
		return this.selectedServices?.length && !this.isSelected;
	}

	get selectedServices() {
		return this.args.selectedServices || A([]);
	}
	@task(function* () {
		const services = getServices(this.args.serviceComponents, this.args.componentsKeyName);
		
		if (this.isItamEnabled) {
			// ITAM mode: Fetch D42 business services
			const serviceIds = services
				.map(service => service.settings?.external_entity_id)
				.filter(id => id); // Filter out null/undefined
			
			if (serviceIds.length) {
				try {
					// Call D42 config-items endpoint with businessapps parameter
					const response = yield this.fetch.request(
						`${D42_API_ENDPOINTS.CONFIG_ITEMS}/?businessapps=${serviceIds.join(',')}`,
						{ method: 'GET' }
					);
					
					// Store the fetched service names in a map for quick lookup
					const serviceNameMap = new Map();
					if (response.businessapps) {
						response.businessapps.forEach(businessApp => {
							serviceNameMap.set(businessApp.businessapp_id, businessApp.name);
						});
					}
					
				// Update serviceName on each status-service record
				services.forEach(service => {
					const entityId = service.settings?.external_entity_id;
					if (entityId && serviceNameMap.has(entityId)) {
						set(service, 'serviceName', serviceNameMap.get(entityId));
					}
				});
			} catch(_error) {
				// silently fail - service names will show as unavailable
			}
			}
		} else {
			// Legacy mode: Fetch ITIL services
			const serviceIds = services.map(service => service.settings.external_display_id);
			if (serviceIds.length) {
				const queryParams = {
					ids: serviceIds.toString(),
					reqType: 'associations',
					module_name: 'status-pages'
				}
				yield this.store.query('service', queryParams);
			}
		}
	}) loadAssetServices;

	constructor() {
		super(...arguments);
		createSelectAllRecord(this.store);
		this.selectAllModel = this.store.peekRecord('status-service', '-1');
		this.stateModel = { isRoot: true, isSelected: this.isSelected, isPartial: this.isPartial, isExpanded: true, components: [] };
		if (this.args.loadServices) {
			this.loadAssetServices.perform();
		}
		if(this.args.hideSelectAllButton) {
			this.shouldShowSelectAll = false;
		}
	}

	selectAllCallBack(isSelected) {
		this.args.onSelectAll?.(isSelected);
		const selectedServices = isSelected ? A([this.selectAllModel]) : A([]);
		this.args.onSelect?.(this.selectAllModel, isSelected, selectedServices);
	}

	getSelectedServices(isSelected, changedServices) {
		if (isSelected) {
			const changedServicesNotExist = changedServices.filter(service => !this.selectedServices?.findBy(service.id));
			return A([...this.selectedServices?.toArray() || [], ...changedServicesNotExist]);
		} else {
			if (this.isSelected) {
				const services = getServices(this.args.serviceComponents, this.args.componentsKeyName);
				return services.filter(service => !changedServices.findBy('id', service.id));
			} else {
				return this.selectedServices?.filter(service => !changedServices.findBy('id', service.id)) || [];
			}
		}
	}

	toggleGroupAccordion(components) {
		components?.forEach((compStateModel) => {
			if (compStateModel.typeId === COMPONENT_TYPES.GROUP) {
				set(compStateModel, 'isExpanded', !this.stateModel.isExpanded);
				this.toggleGroupAccordion(compStateModel.components);
			}
		});
	}

	updateServiceStatus(model) {
		const newStatus = this.selectAllModel.status;
		if(model) {
			model.status = newStatus;
		} else {
			if (newStatus && newStatus !== -1 && this.args.showStatus) {
				let services = [];
				if (this.isSelected || !this.args.isSelectable) {
					services = getServices(this.args.serviceComponents, this.args.componentsKeyName);
				} else {
					services = this.selectedServices;
				}
				services.forEach(service => service.status = newStatus);
			}
		}
	}

	@action
	setStateModel() {
		this.stateModel.isSelected = this.isSelected;
		this.stateModel.isPartial = this.isPartial;
	}

	@action
	setIsSelected(stateModel, isSelected) {
		set(stateModel, 'isSelected', isSelected);
		if (stateModel.typeId === COMPONENT_TYPES.GROUP) {
			set(stateModel, 'isPartial', false);
			stateModel.components.forEach((compStateModel) => {
				this.setIsSelected(compStateModel, isSelected);
			});
		}
	}

	@action
	onSelect(model, isSelected) {
		let isAllSelected = false;
		let isAllUnSelected = false;
		if (isSelected) {
			isAllSelected = this.stateModel.components.every(comp => comp.isSelected);
		} else {
			isAllUnSelected = this.stateModel.components.every(comp => !comp.isSelected && !comp.isPartial);
		}

		if (isAllSelected || isAllUnSelected) {
			this.selectAllCallBack(isSelected);
		} else {
			const changedServices = getServices(model, this.args.componentsKeyName);
			const selectedServices = this.getSelectedServices(isSelected, changedServices);

			this.args.onSelect?.(model, isSelected, selectedServices);
		}
		isSelected && this.updateServiceStatus(model);
	}

	@action
	onSelectAll(e) {
		const isSelected = e.target.checked;
		this.stateModel.components.forEach(stateModel => this.setIsSelected(stateModel, isSelected));
		this.selectAllCallBack(isSelected);
		isSelected && this.updateServiceStatus();
	}

	@action
	toggleAllGroup() {
		this.toggleGroupAccordion(this.stateModel.components);
		set(this.stateModel, 'isExpanded', !this.stateModel.isExpanded);
	}

	@action
	onUpdateStatus(value) {
		if (this.args.showStatus) {
			const newStatus = value?.id;
			if(newStatus) {
				set(this.selectAllModel, 'status', newStatus);
				this.updateServiceStatus();
			} else {
				set(this.selectAllModel, 'status', -1);
			}
			this.args.onServiceUpdateStatus?.();
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		clearSelectAllRecord(this.store);
	}
}

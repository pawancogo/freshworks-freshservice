import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from "@ember/object";
import { A } from '@ember/array';
import { SERVICE_COMPONENTS, workspaceIdFromUrl } from 'freshservice/utils/status-page';
import { COMPONENT_TYPES, MAX_SERVICES, MAX_SUB_GROUP } from 'freshservice/constants/admin/status-page/common';

export default class StatusPageServiceSettingsAddGroupServicesList extends Component {

    @service store;
	@service flashMessages;
	@service intl;
	@service currentAccount;

    @tracked currentGroup = this.args.group;
    @tracked isServiceAdded = this.args.isServiceAdded;

    get statusServices() {
        return this.args.group.components?.filter(component => component.typeId === COMPONENT_TYPES.SERVICE);
    }

    get statusGroups() {
        return this.args.group.components?.filter(component => component.typeId === COMPONENT_TYPES.GROUP);
    }

    get statusComponents() {
        return A([...this.args.components.toArray(), this.args.group]);
    }

    get formScope() {
        if(this.args.formScope) return this.args.formScope;
		return { showErrorMessage: this.args.canShowError };
	}

    get disableAddSubgroup() {
        return this.args.group.components?.length === MAX_SUB_GROUP;
    }

    get isItamEnabled() {
        return this.currentAccount.hasTempFeature('itam_powered_from_device42');
    }

    get isCrossWorkspaceServiceEnabled() {
        return this.currentAccount.hasTempFeature('itom_sp_xws_svccfg');
    }

    @action
    onServiceSave(selectedServices) {
        const servicesLength = SERVICE_COMPONENTS.getStatusServiceIds(this.args.components)?.length;
		if((servicesLength + selectedServices.length) > MAX_SERVICES) {
			this.flashMessages.danger(this.intl.t('fs.status_page.service_settings.info_message_services', {count: MAX_SERVICES}));
		}
        else {
            let insertNewServicesAt, components = this.currentGroup.components, services = [];
            const componentsLength = components.length;
            components.forEach(component => {
                if(component?.typeId === COMPONENT_TYPES.GROUP) {
                    if(!insertNewServicesAt) {
                        insertNewServicesAt = component.position;
                    }
                    component.position = component.position + selectedServices.length;
                }
            })
            if(!insertNewServicesAt) {
                insertNewServicesAt = componentsLength + 1;
            }
            selectedServices.forEach((service, index) => {
                const statusService = this.store.createRecord('status-service', {
                    name: service.name,
                    typeId: COMPONENT_TYPES.SERVICE,
                    position: insertNewServicesAt + index,
                    service: service,
                    status: 0
                });
                
                // Create settings fragment
                const fragmentData = {};

                // Add workspace_id only if cross-workspace feature is enabled
                if (this.isCrossWorkspaceServiceEnabled) {
                    let workspaceId = service.workspaceId;
                    if (!workspaceId && !this.currentAccount.isMultiWorkspaceMode) {
                        workspaceId = workspaceIdFromUrl();
                    }
                    fragmentData.workspace_id = workspaceId;
                }
                
                if (this.isItamEnabled) {
                    // ITAM mode: ONLY set external entity fields (Device42)
                    // Do NOT send external_display_id or external_id - backend rejects them
                    fragmentData.external_entity_id = +service.id;
                    fragmentData.external_entity_type = 'device42_service';
                    fragmentData.external_entity_name = service.name; // Store D42 service name
                } else {
                    // Legacy mode: ONLY set ITIL service fields
                    // Do NOT send external_entity_id or external_entity_type
                    fragmentData.external_display_id = +service.id;
                    fragmentData.external_id = +service.id;
                }

                statusService.settings = this.store.createFragment('fragments/status-page/status-service-settings', fragmentData);
                services.push(statusService);
            });
            components.pushObjects(A([...components.slice(0, insertNewServicesAt - 1), ...services, ...components.slice(insertNewServicesAt - 1, componentsLength)]));
        }
		this.isServiceAdded = false;
    }

    @action
    subgroupSave() {
        const components = this.args.group.components?.length;
        const statusGroup = this.store.createRecord('status-group', {
            name: '',
            typeId: COMPONENT_TYPES.GROUP,
            position: components + 1,
            status: 0
        });
        statusGroup.settings = this.store.createFragment('fragments/status-page/status-group-settings', {
            expand_on_load: false
        });
        this.args.group.components.pushObject(statusGroup);
    }

    @action
    saveService(group) {
        this.currentGroup = group;
        this.isServiceAdded = true;
    }

    @action
    removeEntity(entity, group) {
        const removeIndex = entity.position - 1;
        const parent = group.components;
        parent.removeObject(entity);
        for(let i=removeIndex; i<parent.length; i++) {
            if(parent.objectAt(i).position) {
                parent.objectAt(i).position = parent.objectAt(i).position - 1;
            }
        }
    }
}
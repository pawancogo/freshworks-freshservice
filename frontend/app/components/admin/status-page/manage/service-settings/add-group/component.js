import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from "@ember/object";
import { A } from '@ember/array';
import { SERVICE_COMPONENTS } from 'freshservice/utils/status-page';
import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';


export default class StatusPageServiceSettingsAddGroup extends Component {
    @tracked isServiceAdded = false;
    @tracked isGroupAdded = false;
    @tracked group;
    @tracked canShowError = false;
    @tracked showCancelDialog = false;

    @service store;

    get isEntityAdded() {
        return this.isServiceAdded || this.isGroupAdded;
    }

    get showAddServiceGroupField() {
        return !this.isEntityAdded && this.group.components.length === 0;
    }

    get formScope() {
		return { showErrorMessage: this.canShowError };
	}

    constructor() {
        super(...arguments);
        this.group = this.store.createRecord('status-group', {
            name: null,
            typeId: COMPONENT_TYPES.GROUP,
            position: this.args.components.length + 1,
            status: 0
        });
        this.group.settings = this.store.createFragment('fragments/status-page/status-group-settings', {
            expand_on_load: false
        });
    }

    @action
    onCancel() {
        if(this.group.name?.trim() || this.group.components?.length) {
            this.showCancelDialog = true;
        } else {
            this.cancelAddGroup();
        }
    }

    @action
    cancelAddGroup() {
		SERVICE_COMPONENTS.rollback(A([this.group]));
        this.args.onCancel?.();
    }

    @action
    onSave() {
        this.canShowError = true;
        if(SERVICE_COMPONENTS.validateSave([this.group])) {
            this.args.onSave?.(this.group);
        }
    }

    @action
    subgroupSave() {
        const components = this.group.components?.length;
        const statusGroup = this.store.createRecord('status-group', {
            name: null,
            typeId: COMPONENT_TYPES.GROUP,
            position: components + 1,
            status: 0
        });
        statusGroup.settings = this.store.createFragment('fragments/status-page/status-group-settings', {
            expand_on_load: false
        });
        this.group.components.pushObject(statusGroup);
        this.isGroupAdded = true;
    }
}

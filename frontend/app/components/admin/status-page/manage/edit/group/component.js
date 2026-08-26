import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import EmberObject, { set, action } from '@ember/object';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { alias } from 'macro-decorators';
import { editGroupForm } from 'freshservice/constants/admin/status-page/edit-group';
import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { SERVICE_COMPONENTS, getValidationsByPropertyNames } from 'freshservice/utils/status-page';

export default class AdminStatusPageEditGroupComponent extends Component {
	formSchema = null;
	components = A([]);
	isDeleteGroupModalOpen = false;

	@service intl;
	@service currentAccount;

	@tracked groupModel = null;

	@alias('args.model') model;

	constructor() {
		super(...arguments);
		const formSchema = translatePaths(editGroupForm, this.intl);
		this.formSchema = formSchema;
		this.cloneComponents(this.model.components, this.components);
		this.createGroupModel();
	}

	createGroupModel() {
		// eslint-disable-next-line ember/no-classic-classes
		this.groupModel = EmberObject.extend({
			name: this.model.name,
			components: this.components,
			uptimeHistory: this.model.settings.uptime_history,
			expandOnLoad: this.model.settings.expand_on_load
		}).reopen(getValidationsByPropertyNames(['name', 'components'], this.currentAccount))
		.create(getOwner(this).ownerInjection());
	}

	/**
	 *  Creates a clone of the components array
	 *  such that each cloned component having the reference of the actual component
	 */
	cloneComponents(serviceComponents, clonedComponent) {
		serviceComponents.forEach((comp) => {
			if (comp.typeId === COMPONENT_TYPES.GROUP) {
				let subgroupComponents = A([]);
				this.cloneComponents(comp.components, subgroupComponents);
				clonedComponent.pushObject(EmberObject.extend({
					name: comp.name,
					typeId: comp.typeId,
					position: comp.position,
					components: subgroupComponents,
					actualComponentRef: comp
				}).reopen(getValidationsByPropertyNames(['name', 'components'], this.currentAccount))
				.create(getOwner(this).ownerInjection()));
			} else {
				clonedComponent.pushObject(EmberObject.extend({
					name: comp.name,
					typeId: comp.typeId,
					position: comp.position,
					service: comp.service,
					settings: comp.settings,
					actualComponentRef: comp
				}).reopen(getValidationsByPropertyNames(['name'], this.currentAccount))
				.create(getOwner(this).ownerInjection()));
			}
		});
	}

	updateComponent(clonedComponents) {
		clonedComponents.forEach((comp) => {
			comp.actualComponentRef.name = comp.name;
			if (comp.typeId === COMPONENT_TYPES.GROUP) {
				this.updateComponent(comp.components);
			}
		});
	}

	@action
	saveGroup() {
		if(this.groupModel.validations.isValid) {
			set(this.model, 'name', this.groupModel.name);
			set(this.model, 'settings.uptime_history', this.groupModel?.uptimeHistory);
			set(this.model, 'settings.expand_on_load', this.groupModel?.expandOnLoad);
			this.updateComponent(this.groupModel.components);
			this.args.closeModal();
		}
	}

	@action
	onDeleteGroup() {
		SERVICE_COMPONENTS.removeGroup(this.args.serviceComponents, this.model);
		SERVICE_COMPONENTS.deleteServiceComponents(this.model.components);
		SERVICE_COMPONENTS.setComponentPositions(this.args.serviceComponents);
		this.model.deleteRecord();
		this.args.closeModal();
	}

	@action
	deleteGroup() {
		set(this, 'isDeleteGroupModalOpen', true);
	}
}

import Component from "@glimmer/component";
import EmberObject, { set, action } from '@ember/object';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { alias } from 'macro-decorators';
import { A } from '@ember/array';
import { editSubgroupForm } from 'freshservice/constants/admin/status-page/edit-subgroup';
import {  COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { SERVICE_COMPONENTS, getValidationsByPropertyNames } from 'freshservice/utils/status-page';

export default class AdminStatusPageEditSubgroupComponent extends Component {
  formSchema = null;
  subgroupModel = null;
  components = A([]);
  isDeleteSubgroupModalOpen = false;

  @service intl;
  @service currentAccount;

  @alias('args.serviceComponents') serviceComponents;
  @alias('args.model') model;

  constructor() {
    super(...arguments);
    const formSchema = translatePaths(editSubgroupForm, this.intl);
    this.formSchema = formSchema;
    this.createSubgroupModel();
  }

  createSubgroupModel() {
    const groupField = this.formSchema.fields.find(field => field.name === 'group');
    const choices  = this.serviceComponents.filter((comp) => comp.typeId === COMPONENT_TYPES.GROUP);
    set(groupField, 'getChoices', choices);
    this.components = this.model.components.map((comp) => {
      return EmberObject.extend({
        name: comp.name,
        typeId: comp.typeId,
        position: comp.position,
        service: comp.service,
        settings: comp.settings
      }).reopen(getValidationsByPropertyNames(['name'], this.currentAccount))
      .create(getOwner(this).ownerInjection());
    });

		// eslint-disable-next-line ember/no-classic-classes
    this.subgroupModel = EmberObject.extend({
      group: this.model.statusGroup,
      name: this.model.name,
      components: this.components,
			uptimeHistory: this.model.settings.uptime_history,
			expandOnLoad: this.model.settings.expand_on_load
    }).reopen(getValidationsByPropertyNames(['name', 'components'], this.currentAccount))
		.create(getOwner(this).ownerInjection());
  }

  setGroup() {
    const prevGroup = this.model.statusGroup;
    const currentGroup = this.subgroupModel.group;
    if(prevGroup === currentGroup) return; // do nothing if there is no change in group
    prevGroup.get('components').removeObject(this.model); // remove from the existing group
    // update prevGroup component positions
    SERVICE_COMPONENTS.setComponentPositions(prevGroup.get('components'));
    const currentGroupComponents = currentGroup.get('components');
    currentGroupComponents.pushObject(this.model);
    // update position of the status group
    const position = currentGroupComponents.length;
    set(this.model, 'position', position);
  }

  @action
  saveSubgroup() {
    if(this.subgroupModel.validations.isValid) {
      set(this.model, 'name', this.subgroupModel.name);
			set(this.model, 'settings.uptime_history', this.subgroupModel?.uptimeHistory);
			set(this.model, 'settings.expand_on_load', this.subgroupModel?.expandOnLoad);
      this.setGroup();
      this.subgroupModel.components.forEach((comp, index) => {
        this.model.components.objectAt(index).name = comp.name;
      });
      this.args.closeModal();
    }
  }

  @action
  onDeleteSubgroup() {
    SERVICE_COMPONENTS.removeGroup(this.serviceComponents, this.model);
    SERVICE_COMPONENTS.deleteServiceComponents(this.model.components);
    SERVICE_COMPONENTS.setComponentPositions(this.args.serviceComponents);
    this.model.deleteRecord();
    this.args.closeModal();
  }

  @action
  deleteSubgroup() {
    set(this, 'isDeleteSubgroupModalOpen', true);
  }
}

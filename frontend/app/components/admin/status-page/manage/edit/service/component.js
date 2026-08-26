import Component from "@glimmer/component";
import { tracked } from '@glimmer/tracking';
import EmberObject, { set, action } from '@ember/object';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { alias } from 'macro-decorators';
import moment from 'moment';

import translatePaths from 'freshservice/utils/translate-path-value';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';
import { SERVICE_COMPONENTS, getValidationsByPropertyNames } from 'freshservice/utils/status-page';
import {  COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';
import { editServiceFormSchema } from 'freshservice/constants/admin/status-page/edit-service';

export default class AdminStatusPageEditServiceComponent extends Component {
  formSchema = null;
  serviceModel = {};
  @tracked groupOptions = [];
  @tracked isdeleteServiceModalOpen = false;

	@service intl;
	@service currentAccount;
	@service dateTimeFormats;

  @alias('args.model') model;

  constructor() {
    super(...arguments);
    this.setFormSchema();
    this.createCloneServiceModel();
  }

  setFormSchema() {
    const formSchema = translatePaths(editServiceFormSchema, this.intl);

    const startDateField = formSchema.fields.find(field => field.name === 'startDate');
    const statusGroupField = formSchema.fields.find(field => field.name === 'statusGroup');

    const serviceStartDate = moment(this.model.settings.start_date);
    const last90thDay =  moment().add(-90, 'days');
    const minDate = moment(serviceStartDate).isBefore(last90thDay) ? serviceStartDate : last90thDay;

    set(startDateField, 'fieldOptions', {
      ...startDateField.fieldOptions,
      dateFormat: helpdeskDateFormats[this.dateTimeFormats.currentAccount.dateFormat],
      minDate,
      maxDate: moment() // today
    });

    this.groupOptions = this.getGroupsList(this.args.serviceComponents, []);
    set(statusGroupField, 'getChoices', this.groupOptions);
    this.formSchema = formSchema;
  }

  createCloneServiceModel() {
    const serviceStartDate = moment(this.model.settings.start_date);

		// eslint-disable-next-line ember/no-classic-classes
    this.serviceModel = EmberObject.extend({
      name: this.model.name,
      startDate: serviceStartDate,
      statusGroup: this.model.statusGroup,
			uptimeHistory: this.model.settings.uptime_history
    }).reopen(getValidationsByPropertyNames(['name', 'startDate'], this.currentAccount))
		.create(getOwner(this).ownerInjection());
  }

  setStatusGroup() {
    const prevStatusGroup = this.model.statusGroup;
    const currStatusGroup = this.serviceModel.statusGroup;
    if(prevStatusGroup === currStatusGroup) return;

    const removeServiceComponentFrom =
			prevStatusGroup?.get('components') || this.args.serviceComponents;
		removeServiceComponentFrom.removeObject(this.model);

		const addServiceComponentTo =
			currStatusGroup?.get('components') || this.args.serviceComponents;
		addServiceComponentTo.pushObject(this.model);
  }

  getGroupsList(components, statusGroups) {
    components.forEach(component => {
      if(component.typeId === COMPONENT_TYPES.GROUP) {
        statusGroups.push(component);
        this.getGroupsList(component.components, statusGroups);
      }
    })
    return statusGroups;
  }

  @action
  onFieldChange(_model, propName, value) {
    if(propName === 'statusGroup') {
      if(value.constructor?.modelName === 'status-group') {
        set(_model, propName, value);
      } else {
        set(_model, propName, null);
      }
    } else {
      set(_model, propName, value);
    }
  }

  @action
  saveService() {
    if(this.serviceModel.validations.isValid) {
      set(this.model, 'name', this.serviceModel.name);
      set(this.model, 'settings.start_date', moment(this.serviceModel.startDate).toDate());
			set(this.model, 'settings.uptime_history', this.serviceModel.uptimeHistory);
      this.setStatusGroup();
      SERVICE_COMPONENTS.setComponentPositions(this.args.serviceComponents);
      this.args.closeModal();
    }
  }

  @action
  onDeleteService() {
    SERVICE_COMPONENTS.removeService(this.args.serviceComponents, this.model);
    SERVICE_COMPONENTS.setComponentPositions(this.args.serviceComponents);
    this.model.deleteRecord();
    this.args.closeModal();
  }

  @action
  deleteService() {
    this.isdeleteServiceModalOpen = true;
  }

}

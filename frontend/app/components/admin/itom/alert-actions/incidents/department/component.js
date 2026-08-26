import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import EmberObject, { action, set } from '@ember/object';
import { URLS } from 'freshservice/constants/search';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { getOwner } from "@ember/application";

export default class AdminItomAlertActionsIncidentsDepartmentComponent extends Component {

  @service store;

  @tracked departmentModel = EmberObject.extend({
    actions: {
      department: null
    }
  }).create(getOwner(this).ownerInjection());

  departmentUrlSearch = URLS.DEPARTMENT_SEARCH;

  @action
  onUpdateDepartment(modelObj, fieldName, newValue){
    set(this.departmentModel.actions, fieldName, newValue);
    this.args.model.actions[fieldName] = newValue;
  }

  constructor() {
    super(...arguments);
    if(this.args.model.actions.department?.id) {
      this.loadDepartmentDetails.perform()
    }
  }

  @(task(function* () {
    yield this.store.findRecord('department', this.args.model.actions.department?.id)
    .then((department) => {
      const departmentValue = {id: department.id, value: department.name};
      set(this.departmentModel.actions, 'department', departmentValue)
    })
    .catch(() => {
      set(this.departmentModel.actions.department, 'id', null)
    })
  }).drop()) loadDepartmentDetails;

}
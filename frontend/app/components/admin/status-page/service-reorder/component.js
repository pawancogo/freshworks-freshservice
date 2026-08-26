import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import EmberObject, { action } from '@ember/object';
import { A } from '@ember/array';
import { getOwner } from '@ember/application';
import { validator, buildValidations } from 'ember-cp-validations';
import { COMPONENT_TYPES } from 'freshservice/constants/admin/status-page/common';
import { SERVICE_COMPONENTS } from 'freshservice/utils/status-page';

/**
 * Usage: <Admin::StatusPage::ServiceReorder
 *        @serviceComponents = {{this.statusPage.components}}
          @statusPageModel = {{@model}}
          @onReorderCancel = {{this.onReorderCancel}}
 *        />
 *    @serviceComponents: Array<status-group | status-service>
 *    @statusPageModel: Object
 *    @onReorderCancel: function
 */
export default class AdminStatusPageServiceReorderComponent extends Component {
  @tracked serviceComponentsArray;
  @tracked isSaveButtonDisabled = true;

  model; // this model will be a replica of statusPage model but has only components field to keep track of the validations

  constructor() {
    super(...arguments);
    this.serviceComponentsArray = this.convertEmberComponentRecordsToSimpleComponents(this.args.serviceComponents, null, false);
    this.model = EmberObject.extend({
      components: this.serviceComponentsArray
    }).extend(buildValidations({
      components: validator('has-many')
    })).create(getOwner(this).ownerInjection());
  }

  get isServiceComponentsInvalid() {
    return this.model.get('validations.attrs.components.isInvalid');
  }

  /**
   * 
   * @param {Object<status-group | status-service>} emberComponent -> Object<status-group | status-service>
   * @param {Array<status-group | status-service>} parentComponents 
   * @param {Object<status-group | null>} parent 
   * @param {Boolean} isSubGroup 
   * @returns Object -> simple ember object which is similar to emberComponent
   */
  convertEmberComponentRecordToSimpleComponent(emberComponent, parentComponents, parent, isSubGroup) {
    let componentClone = { 
      id: emberComponent.id, 
      name: emberComponent.name, 
      typeId: emberComponent.typeId,
      parentComponents,
      parent,
      emberComponent,
      isSubGroup
    };
    const validatorObject = {
      name: validator('duplicate-item-in-list', {
        propertyName: 'name',
        listPath: 'parentComponents',
        itemTypePath: 'typeId'
      })
    };
    if(emberComponent.typeId === COMPONENT_TYPES.SERVICE) {
      // Use serviceName if available (ITAM mode), otherwise fetch from service relationship (legacy mode)
      componentClone.serviceName = emberComponent.serviceName || emberComponent.service.get('name');
    } else {
      componentClone.components = this.convertEmberComponentRecordsToSimpleComponents(emberComponent.components, componentClone, true);
      validatorObject['components'] = validator('has-many');
    }
    // adding validation to component
    return EmberObject.extend(componentClone)
    .extend(buildValidations(validatorObject))
    .create(getOwner(this).ownerInjection());
  }

  convertEmberComponentRecordsToSimpleComponents(emberComponents, parent, isSubGroup) {
    let componentsClone = A([]);
    emberComponents.forEach((comp) => {
      componentsClone.pushObject(this.convertEmberComponentRecordToSimpleComponent(comp, componentsClone, parent, isSubGroup));
    });
    return componentsClone;
  }

  /** 
   * @param {Array<status-group | status-service>} components 
   * @returns Array<Objects>
   */
  convertSimpleComponentsToEmberRecords(components) {
    return components.map((component) => {
      const emberComponentRecord = component.emberComponent;
      if(component.typeId === COMPONENT_TYPES.GROUP) {
        emberComponentRecord.components = this.convertSimpleComponentsToEmberRecords(component.components);
      }
      return emberComponentRecord;
    });
  }

  @action
  setSaveButtonDisabledValue(isDisabled) {
    this.isSaveButtonDisabled = isDisabled;
  }
  
  /**
   * This action converts list of simple ember objects to list of ember data records<status-group | status-service>
   * updates the position of the service components
   * and closes the service components reorder form
   */
  @action
  updateServiceComponents() {
    // convert components js array to ember data
    const serviceComponentRecords = this.convertSimpleComponentsToEmberRecords(this.serviceComponentsArray);
    // update position of the service components
    SERVICE_COMPONENTS.setComponentPositions(serviceComponentRecords);
    this.args.statusPageModel.set('components', serviceComponentRecords);
    this.args.onReorderCancel();
  }
}

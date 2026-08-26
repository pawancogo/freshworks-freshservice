
import Component from '@glimmer/component';

import { action, get } from '@ember/object';
import { reads } from 'macro-decorators';

export default class UiComponentsTabbedInputFieldsComponent extends Component {
  currentTab = '';
  @reads('args.schema.fieldOptions') fieldOptions;
  @reads('args.schema.fieldOptions.customFieldOptions') formFieldsOptions;
  @reads('args.formScope.showErrorMessage') showErrorMessage;

  /**
   * Returns the model object from this.args.model using the path specified in 
   * this.fieldOptions.fieldClass.Otherwise, will return the model itself
   *
   * @return {Object} The modal object.
   */
  get modelObj() {
    return this.fieldOptions?.fieldClass ? get(this.args.model, this.fieldOptions.fieldClass) : this.args.model;
  }

  get showError(){
    return this.showErrorMessage && this.args.model.validations.attrs[this.args.propertyName].isInvalid
  }


  @action
  onTabChange(tab) {
    this.currentTab = tab;
  }
}
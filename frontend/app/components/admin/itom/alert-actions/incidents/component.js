import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action, set } from '@ember/object';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { isEmpty } from '@ember/utils';

import { ALERT_RULE_ACTION_INCIDENT_FORM, TICKET_FORM_FIELDS_CUSTOMER_PARTICULAR } from 'freshservice/constants/ams/alert-rule';
import { URLS } from 'freshservice/constants/ticket';
import translatePaths from 'freshservice/utils/translate-path-value';
import { reads } from 'macro-decorators';

export default class AdminItomAlertActionsIncidentsComponent extends Component {

  @service intl;
  @service currentAccount;
  @service currentUser;
	@service fetch;
	@service('request-header') requestHeaderService;
	@service('alerts') alertsService;

  @tracked fieldsArr;
  @tracked fieldRemainingChoices = A([]);
  @tracked initiallyOpened =  false;

  @reads ('args.showError') showError

  ticketFormFields = null;

  constructor() {
		super(...arguments);

    this.loadTicketFields();
  }

  get actionForm() {
    return ALERT_RULE_ACTION_INCIDENT_FORM;
  }

  get dependentComponent(){
    return this.actionForm.dependentComponent;
  }

	get isRulesUpdateDisabled(){
		return this.alertsService.isWFAEnabled;
	}

  get disableAddBtn() {
    return this.fieldRemainingChoices.length === 0 || this.isRulesUpdateDisabled;
  }

  get disableDeleteBtn() {
    return this.isRulesUpdateDisabled || (this.fieldsArr.length <= 1 && !this.fieldsArr[0]?.fieldName);
  }

  async loadTicketFields() {
    //TODO: The loading TICKET FORM FIELDS should implemented by using model. After Ticket list migrated to ember.
    let formFields = await this.fetch.request(URLS.TICKET_FORM_FIELDS, {
      method: 'GET',
      headers: this.requestHeaderService.headers
		}, true).then(res => res.json());

    this.ticketFormFields = formFields?.ticket_fields || null;
    this.translateFieldText();
    this.constructFieldsArr();
    this.constructFieldRemainingChoices();
  }

  translateFieldText() {
    ALERT_RULE_ACTION_INCIDENT_FORM.fieldChoices = ALERT_RULE_ACTION_INCIDENT_FORM.fieldChoices.map( (filter) => {
      let formFieldObj = this.getTicketFormField(filter.value);
      if(formFieldObj && filter.text.startsWith("fs.")){
        let label = formFieldObj.label || filter.value;
        set(filter, 'text', this.intl.t(filter.text, {field: label.toLowerCase()}));
      }
      return filter;
    });
    ALERT_RULE_ACTION_INCIDENT_FORM.fieldChoices = this.removeTicketFormFields(ALERT_RULE_ACTION_INCIDENT_FORM.fieldChoices);
    translatePaths(ALERT_RULE_ACTION_INCIDENT_FORM, this.intl);
  }

  removeTicketFormFields(fieldChoices) {
    for(let fieldName of TICKET_FORM_FIELDS_CUSTOMER_PARTICULAR) {
      let formFieldObj = this.getTicketFormField(fieldName);
      if(!formFieldObj) {
        fieldChoices = fieldChoices.filter((ele) => {
          return ele.value !== fieldName;
        });
      }
    }
    return fieldChoices;
  }


  getTicketFormField(fieldName) {
    return this.ticketFormFields.find((ele) => {
      return ele.name === fieldName;
    })
  }

  constructFieldsArr(){
    let fieldChoices = this.actionForm.fieldChoices;
    this.fieldsArr = this.fieldsArr || [];
    if(!this.args.model.isNew){
      for (const obj of fieldChoices) {
        if(!isEmpty(this.args.model.actions[obj.value])){
          this.fieldsArr.push(this.getFieldObj(obj.value));
        }
      }
    }

    if(this.fieldsArr.length === 0) {
      if(Object.keys(this.args.model.changedAttributes()).length) this.initiallyOpened = true;
      this.fieldsArr.push(this.getFieldObj(""));
    }
  }

  getFieldObj(fieldName){
    return {
      fieldName: fieldName,
      selectedFieldChoice: this.getSelectedFieldChoice(fieldName),
      ticketFormField: this.getTicketFormField(fieldName)
    }
  }

  getSelectedFieldChoice(fieldName){
    return this.actionForm.fieldChoices.filter( (ele) => {
      return ele.value === fieldName;
    });
  }

  getFieldChoice(fieldName) {
    return this.actionForm.fieldChoices.find(ele => ele.value === fieldName);
  }

  constructFieldRemainingChoices() {
    let fieldChoices = this.actionForm.fieldChoices;
    this.fieldRemainingChoices = fieldChoices.filter( (obj) => {
      return !this.fieldsArr.some( (ele) => {
          return ele.fieldName === obj.value;
        });
    });
  }

  getEmptyFieldIndex() {
    let index = -1;
    this.fieldsArr.some((ele, i) => {
      if(ele.fieldName === "") index = i;
      return ele.fieldName === "";
    })
    return index;
  }

  updateFieldArray(newFieldName, index) {
    if(newFieldName === "" && this.getEmptyFieldIndex() > -1) return;

    let newArr = [...this.fieldsArr];
    let newFieldObj = this.getFieldObj(newFieldName);
    if(typeof index === "number") {
      newArr[index] = newFieldObj;
    } else {
      newArr.push(newFieldObj);
    }
    this.fieldsArr = newArr;
    this.constructFieldRemainingChoices();
  }

  deleteFieldArray(index){
    let deletedField = this.fieldsArr.splice(index, 1);
    if(deletedField[0]?.fieldName) {
      this.setDefaultValueToModel(deletedField[0].fieldName);
    }
    if(this.fieldsArr.length === 0){
      this.updateFieldArray("");
    } else {
      this.fieldsArr = [...this.fieldsArr];
    }
    this.constructFieldRemainingChoices()
  }

  updateModel(newObj) {
    this.args.onUpdateModel?.(newObj);
  }

  setDefaultValueToModel(fieldName){
    let newObj = {};
    newObj[fieldName] = this.getFieldChoice(fieldName).defaultValue;
    let fieldObj = this.getFieldChoice(fieldName);
    if(fieldObj.nested_fields) {
      for(let obj of fieldObj.nested_fields) {
        newObj[obj.value] = obj.defaultValue;
      }
    }
    this.updateModel(newObj)
  }

  @action
  addSelectedFieldToChoice(fieldRemainingChoices, selectedFieldChoice) {
    if(selectedFieldChoice[0]) return [...fieldRemainingChoices, {...selectedFieldChoice[0], isSelected: true}];
    return [...fieldRemainingChoices]
  }

  @action
  onUpdateKeyChoice(index, fieldName, newFieldName){
    let isExist = this.fieldsArr.some( (ele) => {
      return ele.fieldName === newFieldName;
    });
    if(!isExist){
      if(fieldName){
        this.setDefaultValueToModel(fieldName);
      }
      this.updateFieldArray(newFieldName, index);
      this.constructFieldRemainingChoices()
    }
  }

  @action
  onAddAction(){
    this.initiallyOpened = true;
    if(this.fieldRemainingChoices.length === 1){
      this.updateFieldArray(this.fieldRemainingChoices[0].value);
    } else {
      // The following two lines are to autofocus the empty field
      let emptyFieldIndex = this.getEmptyFieldIndex();
      if(emptyFieldIndex > -1) this.deleteFieldArray(emptyFieldIndex);
      this.updateFieldArray("");
    }
    //TODO : VVS - Close the placeholder by sending the close action from child to parent
    const placeholderModalCloseBtn = document.querySelector('.placeholder-select-close');
      placeholderModalCloseBtn?.click();
  }

  @action
  onDeleteAction(index){
    this.deleteFieldArray(index);
  }

}

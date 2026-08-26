import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class AdminItomAlertActionsIncidentsCategoryComponent extends Component {

  @tracked dropDownSubCategoryChoices = null;
  @tracked dropDownItemCategoryChoices = null;

  subCategoryLabel = '';
  itemLabel = '';

  constructor() {
    super(...arguments);
    this.loadCategoryLabel();
  }

  get defaultCategoryValue() {
    return this.dropDownCategoryChoices?.find((ele) => {
      return ele.value === this.args.model.actions.category
    });
  }

  get defaultSubCategoryValue() {
    let valObj = this.dropDownSubCategoryChoices?.find((ele) => {
      return ele.value === this.args.model.actions.sub_category;
    });
    return {"sub_category": valObj};
  }

  get defaultItemCategoryValue() {
    let valObj = this.dropDownItemCategoryChoices?.find((ele) => {
      return ele.value === this.args.model.actions.item_category;
    });
    return {"item_category": valObj};
  }

  get dropDownCategoryChoices() {
    let categoryValue = this.args.model.actions.category;
    this.args.ticketFormField?.choices.some( (ele) => {
      if(ele.value === categoryValue) {
        this.loadSubCategoryChoices(ele.nested_options);
        return true;
      }
      return false;
    });
    return this.args.ticketFormField?.choices;
  }


  loadSubCategoryChoices(choices) {
    let subCategoryValue = this.args.model.actions.sub_category;
    choices?.some( (ele) => {
      if(ele.value === subCategoryValue) {
        this.loadItemCategoryChoices(ele.nested_options);
        return true;
      }
      return false;
    });
    this.dropDownSubCategoryChoices = choices;
  }

  loadItemCategoryChoices(choices) {
    this.dropDownItemCategoryChoices = choices;
  }

  loadCategoryLabel() {
    this.args.ticketFormField?.nested_fields.some( (ele) => {
      if(ele.name === 'sub_category'){
        this.subCategoryLabel = ele.label;
      } else if(ele.name === 'item_category'){
        this.itemLabel = ele.label;
      }
    });
  }

  @action
  onUpdateCategory(fieldName, valueObject) {
    this.args.model.actions["sub_category"] = null;
    this.args.model.actions["item_category"] = null;
    this.args.model.actions[fieldName] = valueObject?.value || null;
  }

  @action
  onUpdateSubCategory(model, fieldName, valueObject) {
    this.args.model.actions["item_category"] = null;
    this.args.model.actions[fieldName] = valueObject?.value || null;
  }

  @action
  onUpdateItemCategory(model, fieldName, valueObject) {
    this.args.model.actions[fieldName] = valueObject?.value || null;
  }
}

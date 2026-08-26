import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { getPlaceholders } from 'freshservice/utils/placeholders';
import { LIQUID_FILTERS_URL } from 'freshservice/constants/app-components/placeholders';
import { handleElementFocus, insertAtCursor, insertAtCursorFroala } from 'freshservice/utils/form-field-utils/common';

export default class AppComponentsPlaceholdersComponent extends Component {
  @service intl;
  @service store;

  liquid_Filters = LIQUID_FILTERS_URL;
  focusEvent = (event) => handleElementFocus(this.placeholderEligibleFields, event);

  @tracked selectedModule = {};
  @tracked showPlaceholder = false;
  @tracked placeHoldersContent = {};

  @reads('args.modules') placeholderModules;
  @reads('args.dynamicPlaceholders') dynamicPlaceholders;


  get selectedModulePlaceholders() {
    return this.selectedModule?.placeholders || [];
  }

  get placeholderPurpose() {
    return this.args.purpose || 'tab-';
  }

  get showBtnLabel() {
    return this.args.showBtnLabel || 'fs.common.placeholder.show_placeholder'
  }

  get hideBtnLabel() {
    return this.args.hideBtnLabel || 'fs.common.placeholder.hide_placeholder'
  }

  get placeholderBtnText() {
    return this.intl.t(this.showPlaceholder ? this.hideBtnLabel : this.showBtnLabel)
  }

  get placeholderEligibleFields() {
    // Froala editor has some issues with overriding the classes which we give for wrapper element and hence having class placeholder-target for input elements and data-placeholder="true" for froala editor.
    return document.querySelectorAll('.placeholder-target, [data-placeholder-target="true"]');
  }

  @task(function* () {
    this.placeHoldersContent = yield getPlaceholders(this.placeholderModules, this.dynamicPlaceholders, this.intl);
    if (this.placeholderModules?.length) {
      this.resetPlaceholdersContent()
    }
  }).drop() loadPlaceholders;

  constructor() {
    super(...arguments);
    this.loadPlaceholders.perform();
  }

  resetPlaceholdersContent() {
    this.setSelectedModule(this.placeholderModules[0])
  }

  setSelectedModule(moduleName) {
    this.selectedModule = this.placeHoldersContent[moduleName];
  }

  manipulateEventListeners(addEvents) {
    this.placeholderEligibleFields.forEach((field) => {
      if (addEvents) {
        field.addEventListener('focus', this.focusEvent)
      } else {
        field.removeEventListener('focus', this.focusEvent)
      }
    })
  }

  @action
  addFocusToTargetElements() {
    this.manipulateEventListeners(true)
  }

  @action
  onTabChange(tabValue) {
    const tabModuleName = tabValue.split(this.placeholderPurpose)[1];
    const isValidField = this.placeholderModules.includes(tabModuleName);
    if (isValidField) {
      this.setSelectedModule(tabModuleName)
    }
  }

  @action
  togglePlaceholder() {
    this.showPlaceholder = !this.showPlaceholder;
    if (!this.showPlaceholder) {
      this.resetPlaceholdersContent();
      this.manipulateEventListeners();
    }
  }

  @action
  insertPlaceholderContentAtCursor(content) {
    const targetElement = document.querySelector('.placeholder-target.current-placeholder-target, [data-placeholder-target="true"].current-placeholder-target')
    if (targetElement) {
      const editor = targetElement['data-froala.editor']
      if (editor) {
        insertAtCursorFroala(editor, content)
      } else {
        insertAtCursor(targetElement, content)
      }
    }
  }
}
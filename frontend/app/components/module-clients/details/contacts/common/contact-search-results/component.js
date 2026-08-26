import optionsComponent from 'ember-power-select/components/power-select/options';
import { action } from '@ember/object';

export default class ContactSearchResultsComponent extends optionsComponent {
  @action
  isSelected(optionId, selectedItems) {
    return selectedItems?.some?.(item => item.id == optionId);
  }
}

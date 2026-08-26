import { create, text, clickable, collection } from 'ember-cli-page-object';

export default create({
  label: text('.custom-label-class'),
  placeholder: text('.ember-power-select-placeholder'),
  openDropdown: clickable('.ember-power-select-trigger'),
  options: collection('.ember-power-select-option', {
    text: text(),
  }),
  selectedItem: text('.ember-power-select-selected-item'),
});
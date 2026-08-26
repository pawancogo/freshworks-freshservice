import { create, isVisible, text, clickable } from 'ember-cli-page-object';

export default create({
  scope: '.ember-power-select-option.empty-option',
  isVisible: isVisible(),
  text: text(),
  click: clickable()
});

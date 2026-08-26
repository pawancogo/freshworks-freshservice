import { create, isVisible, text, value, collection, clickable, fillable, hasClass } from 'ember-cli-page-object';

export default create({
  scope: '.placeholder-textarea-container',

  // Visibility
  isVisible: isVisible(),
  isDropdownVisible: isVisible('.placeholder-textarea-dropdown'),
  isErrorVisible: isVisible('.placeholder-textarea-hint.error'),
  isPrefixVisible: isVisible('.placeholder-textarea-prefix'),
  isPlaceholdersWidgetVisible: isVisible('[data-test-id="placeholder-list"]'),

  // Text content
  labelText: text('.placeholder-textarea-label'),
  hintText: text('.placeholder-textarea-hint'),
  prefixText: text('.placeholder-textarea-prefix'),
  activeOptionText: text('.placeholder-textarea-dropdown li.active'),

  // Textarea
  textareaValue: value('#placeholder-textarea'),
  typeInTextarea: fillable('#placeholder-textarea'),

  // Dropdown options
  options: collection('.placeholder-textarea-dropdown li', {
	text: text(),
	click: clickable(),
	isActive: hasClass('active')
  }),
});



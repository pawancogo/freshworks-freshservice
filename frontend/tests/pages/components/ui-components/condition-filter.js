import {
	create,
	collection,
	clickable,
	isVisible,
} from 'ember-cli-page-object';

export default create({
	radios: collection('.radio-field-with-description-input'),
	addButton: clickable('.filter-conditions .btn-add-condition'),
	conditionRows: collection('.filter-conditions .ui-rule-attrs'),
	deleteConditionRow: clickable('.filter-conditions .btn-delete-condition'),
	parentFieldSelector:
		'[data-test-id="drop-down-parent-field"] .ember-basic-dropdown-trigger',
	fieldSelector: '[data-test-id="key-dropdown"] .ember-basic-dropdown-trigger',
	conditionSelector:
		'[data-test-id="condition-dropdown"] .ember-basic-dropdown-trigger',
	isValFieldVisible: isVisible('[formserv-field-name="fieldVal"]'),
});

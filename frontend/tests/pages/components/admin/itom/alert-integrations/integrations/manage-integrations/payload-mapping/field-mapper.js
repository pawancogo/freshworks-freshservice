import { create, collection, clickable, text, isHidden } from 'ember-cli-page-object';

export default create({
	scope: '.payload-label-selector',
	addFieldBtn: {
		scope: '.add-btn',
	},
	fieldSelectorModal: {
		scope: '.field-labels-selector',
		label: collection('.payload-label'),
	},
	selectedLabels: collection('.fs-multiple-option', {
		removeLabel: clickable('button[data-test-id="textfeild-multiselect-pill-close"]'),
		removeLabelHidden: isHidden('button[data-test-id="textfeild-multiselect-pill-close"]'),
		label: text('.fs-multiple-option-text'),
	})
});

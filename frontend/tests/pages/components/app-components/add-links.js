import {
	collection,
  property
} from 'ember-cli-page-object';
import linkField from 'freshservice/tests/pages/components/ui-components/link-field';

export default {
	scope: '.add-links-section',
	links: collection('.links-row', {
		deleteBtn: {
			scope: '.btn-delete-condition'
		},
		linkField: {
			...linkField
		},
	}),
	addBtn: {
		scope: '.btn-add-condition',
		disabled: property('disabled'),
		label: {
			scope: '.btn-add-label'
		}
	},
	addButtonTooltip: {
		scope: '.disable-btn-add-rule-tooltip'
	}
};

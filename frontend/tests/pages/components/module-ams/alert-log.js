import {
	clickable,
	create,
	isVisible,
	text,
	collection,
	property,
} from 'ember-cli-page-object';

export default create({
	isLogTableVisible: isVisible('[data-test-id="alert-logs-table"]'),
	rows: collection('.lt-row', {
		isVisible: isVisible(),
		text: text(),
		cells: collection('.lt-cell', {
			text: text(),
			isVisible: isVisible(),
			button: {
				scope: 'button'
			}
		}),
	}),
	columns: collection('.lt-column'),
	columnCustomiser: {
		isVisible: isVisible('[data-test-id="column-customizer"]'),
		toggle: {
			scope: '[data-test-id="column-customizer"] .ember-basic-dropdown-trigger',
		},
		list: collection('.ember-basic-dropdown-content li input', {
			scope: '.ember-basic-dropdown-content li input',
			text: text(),
			isVisible: isVisible(),
			isChecked: property('checked'),
		}),
		singleSourceBtn: clickable(
			'[data-test-id="column-customizer"] .btn-primary'
		),
		allSourceBtn: clickable(
			'[data-test-id="column-customizer"] .btn-secondary'
		),
	},
});

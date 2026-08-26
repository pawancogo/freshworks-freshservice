import {
	create,
	text,
	attribute,
	clickable,
	collection,
} from 'ember-cli-page-object';

export default create({
	scope: '.editable-sort-list',

	listItems: collection('.sortable-item', {
		text: text('span[data-test-item]'),
		delete: clickable('button[data-test-id="delete-item"]'),
	}),

	dragHandle: {
		scope: '.handle.drag-column',
	},
});

// Define addButton separately (outside the default scope)
export const addButton = create({
	scope: '.add-list-item [data-test-id="add-item"]',
	isDisabled: attribute('disabled'),
	click: clickable(),
});

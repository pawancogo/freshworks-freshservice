import { hbs } from 'ember-cli-htmlbars';

export default {
	title: 'ui-components/editable-sort-list',
	component: 'UiComponentsEditableSortListComponent',
	parameters: {
		docs: {
			description: {
				component:
					'A editable sort list component that allows users to drag and reorder items. It also includes buttons to add and delete list items.',
			},
		},
	},
};

export const Default = {
	render: (args, { globals: { loadTranslations } }) => {
		return {
			template: hbs`
				{{#if this.translationsLoaded}}
					<UiComponents::EditableSortList 
						@dragEndAction={{this.updateLists}} 
						@onDeleteItem={{this.onDeleteItem}}
						@onAddItem={{this.onAddItem}}
						@model={{this.model}}
						@groupName={{this.groupName}}
						@disableAddButton={{this.disableAddButton}}
						@addButtonText={{this.addButtonText}}
						@addBtnTooltipMsg={{this.addBtnTooltipMsg}}
						@listItems={{this.items}} as |item|>
						
						<UiComponents::UiPills @value={{item.name}} />
						
					</UiComponents::EditableSortList>
				{{/if}}
			`,
			context: {
				...args,
				loadTranslations: loadTranslations()
			}
		};
	},

	name: 'Default',

	argTypes: {
		items: {
			type: { name: 'array', required: true },
			description: 'An array of items to display in the sortable list.',
			control: { type: 'object' },
		},
		dragEndAction: {
			action: 'onSortEnd',
			description: 'Triggered when the dragging ends and updates the order.',
		},
		onDeleteItem: {
			action: 'onDeleteItem',
			description: 'Triggered when an item is deleted.',
		},
		onAddItem: {
			action: 'onAddItem',
			description: 'Triggered when adding a new item.',
		},
	},

	args: {
		items: [
			{ id: 1, name: ['Pending', 'In Progress', 'Completed'], position: 1 },
			{ id: 2, name: ['Approved', 'Reviewed'], position: 2 },
			{ id: 3, name: ['Rejected', 'Needs Revision'], position: 3 },
			{ id: 4, name: ['Draft', 'Under Review'], position: 4 },
			{ id: 5, name: ['Submitted', 'Processing', 'Finalized'], position: 5 },
		],
		addButtonText: 'Add Item',
		updateLists: () => {},
		onAddItem: () => {},
		onDeleteItem: () => {}
	},
};
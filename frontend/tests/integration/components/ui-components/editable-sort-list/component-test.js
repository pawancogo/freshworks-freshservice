import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import sinon from 'sinon';
import { hbs } from 'ember-cli-htmlbars';
import { drag } from 'ember-sortable/test-support/helpers';
import editableSortList, {
	addButton,
} from 'freshservice/tests/pages/components/ui-components/editable-sort-list';

module('Integration | Component | EditableSortList', function (hooks) {
	setupRenderingTest(hooks);

	let dragEndSpy, deleteItemSpy, addItemSpy;

	hooks.beforeEach(async function () {
		// Create sinon spies for event handlers
		dragEndSpy = sinon.spy();
		deleteItemSpy = sinon.spy();
		addItemSpy = sinon.spy();

		this.setProperties({
			listItems: [
				{ id: 1, name: 'Item 1' },
				{ id: 2, name: 'Item 2' },
				{ id: 3, name: 'Item 3' },
			],
			disableAddButton: false,
			addButtonText: 'Add Item',
			dragEnd: dragEndSpy,
			onDeleteItem: deleteItemSpy,
			onAddItem: addItemSpy,
		});

		await render(hbs`
			<div>
				<UiComponents::EditableSortList
					@listItems={{this.listItems}}
					@disableAddButton={{this.disableAddButton}}
					@dragEndAction={{this.dragEnd}}
					@onDeleteItem={{this.onDeleteItem}}
					@addButtonText={{this.addButtonText}}
					@onAddItem={{this.onAddItem}}
					as |listItem|
				>
					<span data-test-item>{{listItem.name}}</span>
				</UiComponents::EditableSortList>
			</div>
		`);
	});

	test('it renders list items correctly', function (assert) {
		assert.strictEqual(
			editableSortList.listItems.length,
			3,
			'Renders correct number of items'
		);
	});

	test('Add Item button works', async function (assert) {
		await addButton.click();
		assert.ok(addItemSpy.calledOnce, 'onAddItem is triggered once');
	});

	test('Delete Item button works', async function (assert) {
		await editableSortList.listItems[0].delete();
		assert.ok(deleteItemSpy.calledOnce, 'onDeleteItem is triggered once');

		// Check arguments passed to the spy
		assert.deepEqual(
			deleteItemSpy.getCall(0).args,
			[this.listItems[0]],
			'onDeleteItem received the correct arguments'
		);
	});

	test('Reordering items works', async function (assert) {
		await drag('mouse', editableSortList.dragHandle.scope, () => ({
			dy: 50,
			dx: 0,
		}));
		await settled();
		assert.ok(dragEndSpy.calledOnce, 'dragEnd is triggered once');

		// Check arguments passed to the spy
		const expectedArray = [
			{ id: 2, name: 'Item 2' },
			{ id: 3, name: 'Item 3' },
			{ id: 1, name: 'Item 1' },
		];
		assert.deepEqual(
			dragEndSpy.getCall(0).args,
			[expectedArray],
			'dragEnd received the correct arguments'
		);
	});
});

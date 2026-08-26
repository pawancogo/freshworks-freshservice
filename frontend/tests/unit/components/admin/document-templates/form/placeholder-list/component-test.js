import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setOwner } from '@ember/application';
import { LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';

module('Unit | Component | admin/document-templates/form/placeholder-list', function(hooks) {
	setupTest(hooks);

	hooks.beforeEach(function() {
		// For Glimmer components, we get the class
		this.ComponentClass = this.owner.factoryFor('component:admin/document-templates/form/placeholder-list').class;
	});

	// Helper function to create a testable component instance for Glimmer components
	// Uses Object.create to bypass constructor validation while maintaining prototype chain
	function createComponentInstance(owner, ComponentClass, args = {}) {
		const instance = Object.create(ComponentClass.prototype);
		setOwner(instance, owner);
		// Set up args object for @reads decorators to work
		instance.args = args;
		// Initialize tracked properties that would be set by constructor/decorators
		instance.openConfigureDropdownChoicesPanel = false;
		instance.currentSelectedDropdown = null;
		instance.showDataTypeChangeConfirmModal = false;
		instance.messagePort = undefined;
		instance.dropdownChoicesData = undefined;
		instance.currentlyChangedDataTypeField = undefined;
		instance.currentlyChangedDataTypeFieldOldData = undefined;
		return instance;
	}

	module('eventLifecycleCallback', function() {
		test('stores messagePort when componentMounted action is received', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);
			const mockMessagePort = { postMessage: () => {} };

			// Call eventLifecycleCallback with componentMounted action to cover lines 108-111
			component.eventLifecycleCallback(
				{ action: LIFECYCLE_EVENTS.componentMounted },
				mockMessagePort
			);

			assert.strictEqual(component.messagePort, mockMessagePort, 'messagePort is stored');
		});

		test('does not store messagePort for other actions', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);
			const mockMessagePort = { postMessage: () => {} };

			component.eventLifecycleCallback(
				{ action: 'someOtherAction' },
				mockMessagePort
			);

			assert.strictEqual(component.messagePort, undefined, 'messagePort is not stored');
		});

		test('handles null message gracefully', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);
			const mockMessagePort = { postMessage: () => {} };

			component.eventLifecycleCallback(null, mockMessagePort);

			assert.strictEqual(component.messagePort, undefined, 'messagePort is not stored for null message');
		});

		test('handles undefined message gracefully', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);
			const mockMessagePort = { postMessage: () => {} };

			component.eventLifecycleCallback(undefined, mockMessagePort);

			assert.strictEqual(component.messagePort, undefined, 'messagePort is not stored for undefined message');
		});
	});

	module('getDeletedChoicesIds', function() {
		test('returns IDs of choices that were deleted', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			// Set up currentSelectedDropdown with choices that have IDs to cover lines 116-125
			component.currentSelectedDropdown = {
				choices: [
					{ id: 'c1', value: 'Option 1' },
					{ id: 'c2', value: 'Option 2' },
					{ id: 'c3', value: 'Option 3' }
				]
			};

			// Pass dropdownData with fewer choices to trigger deletion detection
			const result = component.getDeletedChoicesIds({
				choices: [
					{ id: 'c1', value: 'Option 1' },
					{ id: 'c3', value: 'Option 3' }
				]
			});

			assert.deepEqual(result, ['c2'], 'Returns c2 as deleted');
		});

		test('returns empty array when no choices were deleted', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			component.currentSelectedDropdown = {
				choices: [
					{ id: 'c1', value: 'Option 1' },
					{ id: 'c2', value: 'Option 2' }
				]
			};

			const result = component.getDeletedChoicesIds({
				choices: [
					{ id: 'c1', value: 'Option 1' },
					{ id: 'c2', value: 'Option 2' }
				]
			});

			assert.deepEqual(result, [], 'Returns empty array');
		});

		test('ignores choices without id (new choices)', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			component.currentSelectedDropdown = {
				choices: [
					{ id: 'c1', value: 'Option 1' },
					{ value: 'New Option' } // No id - covers the choice.id check on line 120
				]
			};

			const result = component.getDeletedChoicesIds({
				choices: [
					{ value: 'New Option' }
				]
			});

			assert.deepEqual(result, ['c1'], 'Only returns c1, ignores choice without id');
		});

		test('returns multiple deleted IDs', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			component.currentSelectedDropdown = {
				choices: [
					{ id: 'c1', value: 'Option 1' },
					{ id: 'c2', value: 'Option 2' },
					{ id: 'c3', value: 'Option 3' },
					{ id: 'c4', value: 'Option 4' }
				]
			};

			const result = component.getDeletedChoicesIds({
				choices: [
					{ id: 'c2', value: 'Option 2' }
				]
			});

			assert.deepEqual(result, ['c1', 'c3', 'c4'], 'Returns all deleted IDs');
		});

		test('handles empty current choices array', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			component.currentSelectedDropdown = {
				choices: []
			};

			const result = component.getDeletedChoicesIds({
				choices: [{ id: 'c1', value: 'New' }]
			});

			assert.deepEqual(result, [], 'Returns empty array when current choices is empty');
		});

		test('handles empty saved choices array', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			component.currentSelectedDropdown = {
				choices: [
					{ id: 'c1', value: 'Option 1' },
					{ id: 'c2', value: 'Option 2' }
				]
			};

			const result = component.getDeletedChoicesIds({
				choices: []
			});

			assert.deepEqual(result, ['c1', 'c2'], 'Returns all IDs when saved choices is empty');
		});
	});

	module('onSaveConfigureDropdownChoices', function() {
		test('saves dropdown choices correctly and sets deleted_choice_ids', function(assert) {
			const modalSchema = {
				form: {
					deleted_field_ids: []
				}
			};
			const component = createComponentInstance(this.owner, this.ComponentClass, { modalSchema });

			component.openConfigureDropdownChoicesPanel = true;
			component.currentSelectedDropdown = {
				_id: '1',
				type: 'dropdown',
				choices: [{ id: 'c1', value: 'Old' }, { id: 'c2', value: 'To Delete' }],
				fieldOptions: { old: 'data' }
			};

			// Mock the messagePort to cover line 94 in updateReactComponentProps
			let postMessageCalled = false;
			component.messagePort = {
				postMessage: () => {
					postMessageCalled = true;
				}
			};

			// Save with only c1 to trigger deleted_choice_ids calculation (covers lines 136-140)
			component.onSaveConfigureDropdownChoices({
				type: 'dropdown',
				choices: [
					{ id: 'c1', value: 'Option 1' },
					{ value: 'New Option' }
				]
			});

			assert.strictEqual(component.currentSelectedDropdown.type, 'dropdown', 'Type is dropdown');
			assert.strictEqual(component.currentSelectedDropdown.choices.length, 2, 'Has 2 choices');
			assert.deepEqual(component.currentSelectedDropdown.deleted_choice_ids, ['c2'], 'deleted_choice_ids is set');
			assert.deepEqual(component.currentSelectedDropdown.fieldOptions, {}, 'fieldOptions is reset');
			assert.false(component.openConfigureDropdownChoicesPanel, 'Panel is closed');
			assert.true(postMessageCalled, 'postMessage was called via updateReactComponentProps');
		});

		test('saves lookup data source correctly with all fieldOptions', function(assert) {
			const modalSchema = {
				form: {
					deleted_field_ids: []
				}
			};
			const component = createComponentInstance(this.owner, this.ComponentClass, { modalSchema });

			component.openConfigureDropdownChoicesPanel = true;
			component.currentSelectedDropdown = {
				_id: '1',
				type: 'dropdown',
				choices: [{ id: 'c1', value: 'Old' }],
				fieldOptions: {}
			};
			component.messagePort = { postMessage: () => {} };

			// This covers lines 142-145 (lookup branch)
			component.onSaveConfigureDropdownChoices({
				type: 'lookup',
				selectedDataSource: 'employees',
				selectedDisplayValue: 'name'
			});

			assert.strictEqual(component.currentSelectedDropdown.type, 'lookup', 'Type is lookup');
			assert.strictEqual(component.currentSelectedDropdown.fieldOptions.data_source, 'employees', 'Data source is set');
			assert.strictEqual(component.currentSelectedDropdown.fieldOptions.display_attribute, 'name', 'Display attribute is set');
			assert.deepEqual(component.currentSelectedDropdown.choices, [], 'Choices are cleared');
		});

		test('adds field to deleted_field_ids when type changes for existing field', function(assert) {
			const modalSchema = {
				form: {
					deleted_field_ids: []
				}
			};
			const component = createComponentInstance(this.owner, this.ComponentClass, { modalSchema });

			component.openConfigureDropdownChoicesPanel = true;
			component.currentSelectedDropdown = {
				_id: 'existing-id',
				type: 'dropdown',
				choices: [],
				fieldOptions: {}
			};
			component.messagePort = { postMessage: () => {} };

			// Type change from dropdown to lookup triggers lines 133-134
			component.onSaveConfigureDropdownChoices({
				type: 'lookup',
				selectedDataSource: 'employees',
				selectedDisplayValue: 'name'
			});

			assert.ok(
				modalSchema.form.deleted_field_ids.includes('existing-id'),
				'Field ID added to deleted_field_ids'
			);
		});

		test('does not add to deleted_field_ids when type does not change', function(assert) {
			const modalSchema = {
				form: {
					deleted_field_ids: []
				}
			};
			const component = createComponentInstance(this.owner, this.ComponentClass, { modalSchema });

			component.openConfigureDropdownChoicesPanel = true;
			component.currentSelectedDropdown = {
				_id: 'existing-id',
				type: 'dropdown',
				choices: [],
				fieldOptions: {}
			};
			component.messagePort = { postMessage: () => {} };

			// Same type, no deletion needed (covers line 130 check)
			component.onSaveConfigureDropdownChoices({
				type: 'dropdown',
				choices: [{ value: 'New Choice' }]
			});

			assert.strictEqual(
				modalSchema.form.deleted_field_ids.length,
				0,
				'deleted_field_ids remains empty'
			);
		});

		test('does not add to deleted_field_ids for new field without _id', function(assert) {
			const modalSchema = {
				form: {
					deleted_field_ids: []
				}
			};
			const component = createComponentInstance(this.owner, this.ComponentClass, { modalSchema });

			component.openConfigureDropdownChoicesPanel = true;
			component.currentSelectedDropdown = {
				// No _id - this is a new field
				type: 'dropdown',
				choices: [],
				fieldOptions: {}
			};
			component.messagePort = { postMessage: () => {} };

			// Type changes but no _id, so no deletion (covers line 133 condition)
			component.onSaveConfigureDropdownChoices({
				type: 'lookup',
				selectedDataSource: 'employees',
				selectedDisplayValue: 'name'
			});

			assert.strictEqual(
				modalSchema.form.deleted_field_ids.length,
				0,
				'deleted_field_ids remains empty for new field'
			);
		});

		test('calls closeConfigureDropdownChoicesPanel at the end', function(assert) {
			const modalSchema = {
				form: {
					deleted_field_ids: []
				}
			};
			const component = createComponentInstance(this.owner, this.ComponentClass, { modalSchema });

			component.openConfigureDropdownChoicesPanel = true;
			component.currentSelectedDropdown = {
				type: 'dropdown',
				choices: [],
				fieldOptions: {}
			};

			let updatePropsCalled = false;
			component.messagePort = {
				postMessage: () => {
					updatePropsCalled = true;
				}
			};

			// This covers line 147 - closeConfigureDropdownChoicesPanel call
			component.onSaveConfigureDropdownChoices({
				type: 'dropdown',
				choices: [{ value: 'Choice' }]
			});

			assert.false(component.openConfigureDropdownChoicesPanel, 'Panel is closed via closeConfigureDropdownChoicesPanel');
			assert.true(updatePropsCalled, 'updateReactComponentProps was called');
		});
	});

	module('closeConfigureDropdownChoicesPanel', function() {
		test('closes panel and calls updateReactComponentProps with messagePort', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			// Set up state to cover lines 152-153
			component.openConfigureDropdownChoicesPanel = true;
			component.dropdownChoicesData = {
				label: 'test',
				choices: [],
				fieldOptions: {}
			};

			let postMessageCalled = false;
			let capturedMessage = null;
			component.messagePort = {
				postMessage: (msg) => {
					postMessageCalled = true;
					capturedMessage = msg;
				}
			};

			// Call closeConfigureDropdownChoicesPanel to cover lines 152-153
			component.closeConfigureDropdownChoicesPanel();

			assert.false(component.openConfigureDropdownChoicesPanel, 'Panel is closed (line 152)');
			assert.true(postMessageCalled, 'postMessage was called via updateReactComponentProps (line 153)');
			assert.strictEqual(capturedMessage.action, 'updateFieldData', 'Message action is correct');
			assert.false(capturedMessage.payload.isOpen, 'isOpen is false after closing');
		});

		test('closes panel even when messagePort is not available', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			component.openConfigureDropdownChoicesPanel = true;
			component.messagePort = null;

			// Should not throw, covers line 152
			component.closeConfigureDropdownChoicesPanel();

			assert.false(component.openConfigureDropdownChoicesPanel, 'Panel is closed');
		});
	});

	module('updateReactComponentProps', function() {
		test('sends message via messagePort when available - covers line 94', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			component.openConfigureDropdownChoicesPanel = true;
			component.dropdownChoicesData = {
				label: 'test',
				choices: [{ value: 'Option 1' }],
				fieldOptions: {}
			};

			let capturedMessage = null;
			// Set messagePort to cover the if branch and line 94
			component.messagePort = {
				postMessage: (msg) => {
					capturedMessage = msg;
				}
			};

			// Call updateReactComponentProps directly to cover line 94
			component.updateReactComponentProps();

			assert.ok(capturedMessage, 'postMessage was called (line 94)');
			assert.strictEqual(capturedMessage.action, 'updateFieldData', 'Action is correct');
			assert.true(capturedMessage.payload.isOpen, 'isOpen is true');
			assert.deepEqual(capturedMessage.payload.fieldData, component.dropdownChoicesData, 'fieldData is correct');
		});

		test('sends correct payload structure via postMessage', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			component.openConfigureDropdownChoicesPanel = false;
			component.dropdownChoicesData = {
				label: 'field_label',
				choices: [{ id: 'c1', value: 'Choice 1' }, { value: 'Choice 2' }],
				fieldOptions: { data_source: 'test' }
			};

			let capturedMessage = null;
			component.messagePort = {
				postMessage: (msg) => {
					capturedMessage = msg;
				}
			};

			component.updateReactComponentProps();

			assert.strictEqual(capturedMessage.action, 'updateFieldData', 'Action is updateFieldData');
			assert.false(capturedMessage.payload.isOpen, 'isOpen reflects component state');
			assert.strictEqual(capturedMessage.payload.fieldData.label, 'field_label', 'fieldData.label is correct');
			assert.strictEqual(capturedMessage.payload.fieldData.choices.length, 2, 'fieldData.choices has correct length');
		});

		test('logs warning when messagePort is not available', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			component.messagePort = null;

			// Should not throw - covers else branch
			component.updateReactComponentProps();

			assert.ok(true, 'Does not throw when messagePort is null');
		});

		test('handles undefined messagePort gracefully', function(assert) {
			const component = createComponentInstance(this.owner, this.ComponentClass);

			component.messagePort = undefined;

			// Should not throw
			component.updateReactComponentProps();

			assert.ok(true, 'Does not throw when messagePort is undefined');
		});
	});
});

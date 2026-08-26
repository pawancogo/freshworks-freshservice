import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor, fillIn, triggerEvent } from '@ember/test-helpers';
import { set } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { FIELD_TYPE, buildFormulaField, buildFormulaFieldWithHint } from 'freshservice/mirage/factories/service-item-field';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

// ============================================
// Edit Requested Item - Formula Field Test Cases
// ============================================
// These tests verify formula field behavior in the edit requested item form
// Formula fields should be read-only, update live when input fields change,
// and not be sent in the update API call
// Formula evaluation API is mocked in mirage/endpoints/expression-evaluation.js
// Uses ticket ID 999 and requested item ID 999 from fixtures
// Custom field schemas are generated using 'service-item-field' factory

// Helper to find a field input by label text
function findFieldInput(labelText) {
	const formFields = document.querySelectorAll('.service-request-custom-fields-form .form-field');
	let foundInput = null;
	
	formFields.forEach(field => {
		const label = field.querySelector('label');
		if (label && label.textContent.includes(labelText)) {
			foundInput = field.querySelector('input');
		}
	});
	
	return foundInput;
}

// Helper to get formula field value by label
function getFormulaFieldValue(labelText) {
	const input = findFieldInput(labelText);
	return input ? input.value : null;
}

module('integration | component | module-tickets | requested-items | edit-item | formula-fields', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks, {
		fs: {
			service_request: {
				item_selected: 'Item selected'
			},
			request_items: {
				edit_item: 'Edit Item'
			},
			common: {
				update: 'Update'
			}
		}
	});
	setupSinonSandbox(hooks);
	setLocaleAndTimeZoneForMoment(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser({
			privileges: ['edit_ticket_properties'],
			scoped_privileges: { 0: ['edit_ticket_properties'], 1: [], 2: [], 3: [] },
			language: 'en'
		});
		stubCurrentAccount({
			features: ['service_catalog'],
			temp_features: ['itsm_sr_item_attachment'],
			currencySymbol: '$',
			dateFormat: '1',
			timeFormat: '24h',
			currentWorkspaceId: 1
		});

		// Load all fixtures
		this.server.loadFixtures('tickets');
		this.server.loadFixtures('requestedItems');
		this.server.loadFixtures('service-categories');

		set(this, 'store', this.owner.lookup('service:store'));
		
		// Load the service request (ticket 999 from fixtures)
		const serviceRequest = await this.store.findRecord('ticket', 999);
		this.set('serviceRequest', serviceRequest);
		this.serviceRequest.set('workspaceId', 1);
		
		// Mock toggle modal function
		this.set('toggleModal', () => {});
	});

	// Helper to set up service item with custom fields for testing
	function setupServiceItemWithFields(context, customFields) {
		// Mock the service item endpoint with custom fields
		context.server.get('/api/_/catalog/service-items/:id', () => {
			return { 
				service_item: {
					id: 999,
					name: 'Formula Test Item',
					display_id: 999,
					deleted: false,
					cost_visibility: true,
					quantity_visibility: true,
					item_type: { id: 1, name: 'permanent' },
					custom_fields: customFields,
					form_id: 999
				}
			};
		});
	}

	// Render the edit component directly
	async function renderEditForm(context) {
		// Fetch the requested item via API (this will call the mocked edit endpoint)
		const reqItem = await context.store.findRecord('requested-item', 999);
		
		// Set the item property that the component needs
		reqItem.set('item', {
			id: 999,
			name: 'Formula Test Item',
			display_id: 999,
			item_type: { id: 1, name: 'permanent' }
		});
		
		context.set('reqItem', reqItem);

		await render(hbs`
			<ModuleTickets::Details::RequestedItems::EditItem
				@reqItem={{this.reqItem}}
				@serviceRequest={{this.serviceRequest}}
				@toggleModal={{this.toggleModal}}
				@modalTriggerId="test-modal-trigger"
			/>
		`);
		
		// Wait for the form to load (component runs async tasks)
		await waitFor('.service-request-custom-fields-form', { timeout: 5000 });
	}

	// Helper to build a regular field using the factory
	function buildField(server, overrides = {}) {
		return server.build('service-item-field', overrides);
	}

	test('[test-id: 61786715] - Verify formula field calculations happen on blur of parameterized fields in edit form', async function (assert) {
		// Set up service item with formula field
		const customFields = [
			buildField(this.server, { id: 'field-1', name: 'input_num', label: 'Input Number', position: 1, type: FIELD_TYPE.NUMBER }),
			buildFormulaField(this.server, '({{input_num}}*{{input_num}})', ['input_num'], { id: 'field-2', name: 'formula_output', label: 'Formula Output', position: 2, type: FIELD_TYPE.NUMBER })
		];
		setupServiceItemWithFields(this, customFields);
		
		await renderEditForm(this);
		await waitFor('.service-request-custom-fields-form');
		
		// Find input field
		const inputField = findFieldInput('Input Number');
		assert.ok(inputField, 'Input Number field is present');
		
		// Get initial formula field value (should be empty/null since no value yet)
		const initialValue = getFormulaFieldValue('Formula Output');
		const initialIsEmpty = initialValue === null || initialValue === '' || initialValue === undefined;
		assert.ok(initialIsEmpty, 'Formula field is empty/null initially before input');
		
		// Fill input value and trigger blur to ensure calculation completes
		await fillIn(inputField, '8');
		await triggerEvent(inputField, 'blur');
		
		// Check formula field value after blur - should be 8 * 8 = 64
		const valueAfterBlur = getFormulaFieldValue('Formula Output');
		const valueChanged = valueAfterBlur !== initialValue;
		const hasValue = valueAfterBlur !== null && valueAfterBlur !== '';
		const calculationTriggered = valueChanged && hasValue;
		
		assert.ok(calculationTriggered, 'Formula calculation triggered after input');
		
		// Verify the calculated value is correct
		const numericValue = parseFloat(valueAfterBlur);
		assert.strictEqual(numericValue, 64, 'Formula calculated correctly: 8 * 8 = 64');
		
		// ADDITIONAL TEST: Change the input value and verify formula recalculates
		await fillIn(inputField, '5');
		await triggerEvent(inputField, 'blur');
		
		const newValue = getFormulaFieldValue('Formula Output');
		const newNumericValue = parseFloat(newValue);
		assert.strictEqual(newNumericValue, 25, 'Formula recalculates on input change: 5 * 5 = 25');
	});
});

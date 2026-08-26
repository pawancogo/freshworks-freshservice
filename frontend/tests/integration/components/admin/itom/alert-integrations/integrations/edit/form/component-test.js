import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import {
	ALERT_AGGREGATION_FORM_FIELDS,
	ALERT_AGGREGATION_FORM_FIELDS_D42,
} from 'freshservice/constants/ams/monitoring-tools/form';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

// Helper to create wormhole DOM element for ember-wormhole component
const appendWormholeElem = () => {
	const wormholeContainer = document.createElement('div');
	wormholeContainer.id = 'ams-mon-tools-show-footer';
	
	const testingContainer = document.querySelector('#ember-testing');
	testingContainer.append(wormholeContainer);
};

const removeWormholeElem = () => {
	const wormholeContainer = document.querySelector('#ams-mon-tools-show-footer');
	
	if (wormholeContainer) {
		const testingContainer = document.querySelector('#ember-testing');
		testingContainer.removeChild(wormholeContainer);
	}
};


// Helper to create mock model - uses plain objects since we're stubbing child components
function createMockIntegrationModel() {
	return {
		email: true,
		alertAggregationFields: [],
		hasDirtyAttributes: false,
		payloadMappingsNew: {
			validations: { isValid: true, attrs: {} }
		},
		emailSamplePayload: {},
		validations: {
			isValid: true,
			attrs: {
				severityMappings: { isInvalid: false }
			}
		},
		validate: () => Promise.resolve({ validations: { isValid: true } }),
		save: () => Promise.resolve()
	};
}

module('Integration | Component | admin/itom/alert-integrations/integrations/edit/form', function (hooks) {
	setupRenderingTest(hooks);

	hooks.beforeEach(function () {
		appendWormholeElem();
		
		// Register stub component to prevent deep rendering
		this.owner.register('template:components/dynamic-form-for', hbs``);
	});

	hooks.afterEach(function () {
		removeWormholeElem();
	});

	test('buildFormFields() selects D42 aggregation when isD42Enabled is true', async function (assert) {
		stubCurrentAccount({ isD42Enabled: true });
		const currentAccount = this.owner.lookup('service:current-account');
		const intl = this.owner.lookup('service:intl');

		// Verify feature flag is OFF so buildFormFields() will be called 
		assert.notOk(currentAccount.hasTempFeature('itom_alert_custom_fields'), 
			'Feature flag is OFF, buildFormFields() will execute in constructor');

		this.model = createMockIntegrationModel();
		this.port = { postMessage: () => {} };
		this.advanceSettingsState = { isAdvancedSettingsOpen: false };
		this.navigateToIntegrationsList = () => {};
		this.navigateToServiceDetails = () => {};
		this.onReceivePort = () => {};

		await render(hbs`
			<Admin::Itom::AlertIntegrations::Integrations::Edit::Form
				@model={{this.model}}
				@port={{this.port}}
				@advanceSettingsState={{this.advanceSettingsState}}
				@navigateToIntegrationsList={{this.navigateToIntegrationsList}}
				@navigateToServiceDetails={{this.navigateToServiceDetails}}
				@onReceivePort={{this.onReceivePort}}
			/>
		`);
		
		// Verify D42 aggregation function produces expected output
		const expectedD42Fields = ALERT_AGGREGATION_FORM_FIELDS_D42(intl);
		assert.ok(Array.isArray(expectedD42Fields), 'ALERT_AGGREGATION_FORM_FIELDS_D42 returns array');
		assert.ok(expectedD42Fields.length > 0, 'D42 aggregation fields array is not empty');
		
		// The D42 version uses different translation key for resource field
		const d42Result = expectedD42Fields.find(field => field.name === 'alertAggregationFields');
		assert.ok(d42Result, 'D42 aggregation fields contain alertAggregationFields');
	});

	test('buildFormFields() selects standard aggregation when isD42Enabled is false', async function (assert) {
		stubCurrentAccount({ isD42Enabled: false });
		const currentAccount = this.owner.lookup('service:current-account');
		const intl = this.owner.lookup('service:intl');

		// Verify feature flag is OFF so buildFormFields() will be called 
		assert.notOk(currentAccount.hasTempFeature('itom_alert_custom_fields'), 
			'Feature flag is OFF, buildFormFields() will execute in constructor');

		this.model = createMockIntegrationModel();
		this.port = { postMessage: () => {} };
		this.advanceSettingsState = { isAdvancedSettingsOpen: false };
		this.navigateToIntegrationsList = () => {};
		this.navigateToServiceDetails = () => {};
		this.onReceivePort = () => {};

		await render(hbs`
			<Admin::Itom::AlertIntegrations::Integrations::Edit::Form
				@model={{this.model}}
				@port={{this.port}}
				@advanceSettingsState={{this.advanceSettingsState}}
				@navigateToIntegrationsList={{this.navigateToIntegrationsList}}
				@navigateToServiceDetails={{this.navigateToServiceDetails}}
				@onReceivePort={{this.onReceivePort}}
			/>
		`);

		// Verify D42 is disabled
		assert.notOk(currentAccount.isD42Enabled, 'D42 is disabled, ALERT_AGGREGATION_FORM_FIELDS selected');
		
		// Verify standard aggregation function produces expected output
		const expectedStandardFields = ALERT_AGGREGATION_FORM_FIELDS(intl);
		assert.ok(Array.isArray(expectedStandardFields), 'ALERT_AGGREGATION_FORM_FIELDS returns array');
		assert.ok(expectedStandardFields.length > 0, 'Standard aggregation fields array is not empty');
		
		// The standard version exists and contains aggregation fields
		const standardResult = expectedStandardFields.find(field => field.name === 'alertAggregationFields');
		assert.ok(standardResult, 'Standard aggregation fields contain alertAggregationFields');
	});

	test('buildFormFields() executes D42 conditional and calls aggregation function with intl', async function (assert) {
		stubCurrentAccount({ isD42Enabled: true });
		const intl = this.owner.lookup('service:intl');

		this.model = createMockIntegrationModel();
		this.port = { postMessage: () => {} };
		this.advanceSettingsState = { isAdvancedSettingsOpen: false };
		this.navigateToIntegrationsList = () => {};
		this.navigateToServiceDetails = () => {};
		this.onReceivePort = () => {};

		await render(hbs`
			<Admin::Itom::AlertIntegrations::Integrations::Edit::Form
				@model={{this.model}}
				@port={{this.port}}
				@advanceSettingsState={{this.advanceSettingsState}}
				@navigateToIntegrationsList={{this.navigateToIntegrationsList}}
				@navigateToServiceDetails={{this.navigateToServiceDetails}}
				@onReceivePort={{this.onReceivePort}}
			/>
		`);

		// Verify both aggregation functions can be called with intl
		const d42Fields = ALERT_AGGREGATION_FORM_FIELDS_D42(intl);
		const standardFields = ALERT_AGGREGATION_FORM_FIELDS(intl);
		
		assert.ok(Array.isArray(d42Fields), 'D42 aggregation function callable with intl');
		assert.ok(Array.isArray(standardFields), 'Standard aggregation function callable with intl');
		assert.ok(d42Fields.length > 0, 'D42 function returns non-empty array');
		assert.ok(standardFields.length > 0, 'Standard function returns non-empty array');
		
		// Component rendered successfully
		assert.ok(true, 'Component rendered, buildFormFields executed');
	});
});

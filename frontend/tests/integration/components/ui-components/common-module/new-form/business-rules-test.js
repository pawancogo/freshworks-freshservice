import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubLocations } from 'freshservice/tests/lib/stub-locations';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';

import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import NewTicket from 'freshservice/tests/pages/components/module-tickets/new-ticket';
import requesters from 'freshservice/mirage/fixtures/requesters';
import { MODULE_URLS } from 'freshservice/utils/common';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { MODULE_CONFIG as PROBLEM_MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import {
	TICKET_EXCLUDED_FIELDS,
	TICKET_DEFAULT_SELECTED_OPTIONS,
	NEW_TICKET_FIELDS_MAP
} from 'freshservice/constants/tickets/new-ticket';
import {
	PROBLEM_DEFAULT_SELECTED_OPTIONS,
	NEW_PROBLEM_FIELDS_MAP
} from 'freshservice/constants/problems/new-problem';
import { NEW_TICKET_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/ticket';
import { NEW_PROBLEM_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/problem';
import BUSINESS_RULES  from 'freshservice/mirage/fixtures/business-rules';
import PROBLEM_BUSINESS_RULES from 'freshservice/mirage/fixtures/problem-business-rules';
import { A } from '@ember/array';

const renderComponent = async () => {
	await render(
		hbs`<UiComponents::CommonModule::NewForm @config={{this.config}} @buttonsTargetId="form-footer"/>`
	);

	await settled();
};

module('Integration | Component | ui-components/common-module/new-form - Business Rules', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.server.loadFixtures('ticketFormFields');
		const enabledFeatures = {
			temp_features: [],
			features: ['business_rules']
		};
		stubCurrentAccount(enabledFeatures);
		stubRouter();

		this.set('config', {
			module: MODULE_CONFIG.module,
			excludedFields: TICKET_EXCLUDED_FIELDS,
			defaultSelectedOptions: TICKET_DEFAULT_SELECTED_OPTIONS,
			listView: 'tickets.view',
			detailsView: MODULE_URLS.tickets,
			fieldsMap: NEW_TICKET_FIELDS_MAP,
			fieldConfig: NEW_TICKET_FILED_CONFIG,
			formTitle: 'fs.tickets.new_incident'
		});
	});

    hooks.beforeEach(async function() {
			this.server.get('/api/_/ticket_form_fields', () => ({
				ticket_fields: this.server.db.ticketFormFields
			}));
			this.store = this.owner.lookup('service:store');
    });

		// Utility function to override the API
		function overrideBusinessRulesApi(server) {
			server.get('/api/_/ws/:id/business_rules', () => {
					return { business_rules: A(BUSINESS_RULES) };
			});
		}

	hooks.afterEach(async function() {
		this.store.unloadAll('ticket');
		this.store.unloadAll('ticket-form-field');
		this.owner.destroy('service:store');
    });

    // #1
	test('Verify - Business rules has not loaded without enabling `business_rules` feature', async function (assert) {
		const withoutBRFeature = {
			temp_features: []
		};
		stubCurrentAccount(withoutBRFeature);
		overrideBusinessRulesApi(this.server);

		await renderComponent();

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', "[Status] field is selected with default value");

		let sourceField = await FormFields.getDataForField('source', true);
		assert.equal(sourceField.properties.editable, true, '[Source] field is enabled by default');

		let urgencyField = await FormFields.getDataForField('urgency', true);
		assert.equal(urgencyField.properties.editable, true, '[Urgency] field is enabled by default');

		let impactField = await FormFields.getDataForField('impact', true);
		assert.equal(impactField.properties.editable, true, '[Impact] field is enabled by default');

		let priorityField = await FormFields.getDataForField('priority', true);
		assert.equal(priorityField.properties.editable, true, '[Priority] field is enabled by default');

		await FormFields.selectSingle('status', '1'); // '1' - (option index)
		statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Pending', 'Updated [Status] field selected value as Pending');

		sourceField = await FormFields.getDataForField('source', true);
		assert.notEqual(sourceField.properties.editable, false, 'Failed to Update [Source] field to Disabled state');

		urgencyField = await FormFields.getDataForField('urgency', true);
		assert.notEqual(urgencyField.properties.editable, false, 'Failed to Update [Urgency] field to Disabled state');

		impactField = await FormFields.getDataForField('impact', true);
		assert.notEqual(impactField.properties.editable, false, 'Failed to Update [Impact] field to Disabled state');
	});

	// #2
	test('Enable Business rules and Verify BR actions in fields and its reversal', async function (assert) {
		const TEST_ACCOUNT = {
			features: ["business_rules"],
		};
		this.server.get('/search/autocomplete/requesters', () => ({ results: requesters }));
		stubCurrentAccount(TEST_ACCOUNT);
		overrideBusinessRulesApi(this.server);

		await renderComponent();

		let statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Open', "[Status] field is selected with default value");

		let sourceField = await FormFields.getDataForField('source', true);
		assert.true(sourceField.properties.editable, '[Source] field is enabled by default');

		let urgencyField = await FormFields.getDataForField('urgency', true);
		assert.true(urgencyField.properties.editable, '[Urgency] field is enabled by default');

		let impactField = await FormFields.getDataForField('impact', true);
		assert.true(impactField.properties.editable, '[Impact] field is enabled by default');

		let categoryField = await FormFields.getDataForField('category', true);
		assert.false(categoryField.properties.required, '[Category] field is optional by default');

		await FormFields.selectSingle('status', '1'); // '1' - (option index)
		await FormFields.autocompleteSelectMultiple('requestedForId', requesters[0].value, '0');
		statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Pending', 'Updated [Status] field selected value as Pending');

		sourceField = await FormFields.getDataForField('source', true);
		assert.false(sourceField.properties.editable, 'Updated [Source] field to Disabled state');

		urgencyField = await FormFields.getDataForField('urgency', true);
		assert.false(urgencyField.properties.editable, 'Updated [Urgency] field to Disabled state');

		impactField = await FormFields.getDataForField('impact', true);
		assert.false(impactField.properties.editable, 'Updated [Impact] field to Disabled state');

		categoryField = await FormFields.getDataForField('category', true);
		assert.true(categoryField.properties.required, 'Updated [Category] field is Required state');

		let priorityField = await FormFields.getDataForField('priority', true);
		assert.false(priorityField.properties.required, 'Updated [priorityField] field to Optional state');
		assert.true(priorityField.properties.editable, 'Updated [priorityField] field to Editable state');

		await FormFields.selectSingle('status', '2'); // '1' - (option index)
		statusField = await FormFields.getDataForField('status', true);
		assert.equal(statusField.selected, 'Resolved', 'Updated [Status] field selected value as Resolved');

		sourceField = await FormFields.getDataForField('source', true);
		assert.true(sourceField.properties.editable, 'Reversed [Source] field to Enabled state');

		urgencyField = await FormFields.getDataForField('urgency', true);
		assert.true(urgencyField.properties.editable, 'Reversed [Urgency] field to Enabled state');

		impactField = await FormFields.getDataForField('impact', true);
		assert.true(impactField.properties.editable, 'Reversed [Impact] field to Enabled state');

		categoryField = await FormFields.getDataForField('category', true);
		assert.false(categoryField.properties.required, 'Reversed [Category] field to Optional state');

		this.owner.destroy("service:current-account");
	});

	// 3
	test('Business rules - custom lookup field - valid selected value - test', async function (assert) {
		const TEST_ACCOUNT = {
			features: ["business_rules"],
		};
		stubCurrentAccount(TEST_ACCOUNT);
		overrideBusinessRulesApi(this.server);

		await renderComponent();
		await FormFields.autocompleteSelectMultiple('customFields.lf_custom_lookup_depts', 'Sales', '0');
		await FormFields.selectSingle('status', '1');

		let deptLookupField = await FormFields.getDataForField('customFields.lf_custom_lookup_depts', true);
		assert.equal(deptLookupField.selected, 'Sales', "[Department single Lookup] field is selected with valid value");

		this.owner.destroy("service:current-account");
	});

	// 4
	test('Business rules - custom lookup field - invalid selected value - test', async function (assert) {
		const TEST_ACCOUNT = {
			features: ["business_rules"],
		};
		stubCurrentAccount(TEST_ACCOUNT);
		overrideBusinessRulesApi(this.server);

		await renderComponent();
		await FormFields.autocompleteSelectMultiple('customFields.lf_custom_lookup_depts', 'HR', '0');
		await FormFields.selectSingle('status', '1');

		let deptLookupField = await FormFields.getDataForField('customFields.lf_custom_lookup_depts', true);
		assert.notEqual(deptLookupField.selected, 'Sales', "[Department single Lookup] field invalid selection has been cleared");

		this.owner.destroy("service:current-account");
	});

	// 5
	test('Business rules - custom multi lookup field - valid selected value - test', async function (assert) {
		const TEST_ACCOUNT = {
			features: ["business_rules"],
		};
		stubCurrentAccount(TEST_ACCOUNT);
		overrideBusinessRulesApi(this.server);

		await renderComponent();
		await FormFields.autocompleteSelectMultiple('customFields.msf_lf_department_custom_multi_lookup', 'Sales', '0');
		await FormFields.selectSingle('status', '1');

		let deptLookupField = await FormFields.getDataForField('customFields.msf_lf_department_custom_multi_lookup', true);
		assert.equal(deptLookupField.selected, 'Sales', "[Department multi Lookup] field is selected with valid value");

		this.owner.destroy("service:current-account");
	});

	// 6
	test('Business rules - custom multi lookup field - invalid selected value - test', async function (assert) {
		const TEST_ACCOUNT = {
			features: ["business_rules"],
		};
		stubCurrentAccount(TEST_ACCOUNT);
		overrideBusinessRulesApi(this.server);

		await renderComponent();
		await FormFields.autocompleteSelectMultiple('customFields.msf_lf_department_custom_multi_lookup', 'HR', '0');
		await FormFields.selectSingle('status', '1');

		let deptLookupField = await FormFields.getDataForField('customFields.msf_lf_department_custom_multi_lookup', true);
		assert.notEqual(deptLookupField.selected, 'Sales', "[Department multi Lookup] field invalid selection has been cleared");

		this.owner.destroy("service:current-account");
	});

	// 7
	test('Business rules - custom multi lookup field - valid & invalid selected values combination handling - test', async function (assert) {
		const TEST_ACCOUNT = {
			features: ["business_rules"],
		};
		stubCurrentAccount(TEST_ACCOUNT);
		overrideBusinessRulesApi(this.server);

		await renderComponent();
		await FormFields.autocompleteSelectMultiple('customFields.msf_lf_department_custom_multi_lookup', 'HR', '0');
		await FormFields.autocompleteSelectMultiple('customFields.msf_lf_department_custom_multi_lookup', 'Sales', '0');
		await FormFields.selectSingle('status', '1');

		let deptLookupField = await FormFields.getDataForField('customFields.msf_lf_department_custom_multi_lookup', true);
		assert.equal(deptLookupField.selected, 'Sales', "[Department multi Lookup] field partial invalid selection has been cleared");

		this.owner.destroy("service:current-account");
	});

	// 8
	test('Business rules - location lookup field - test', async function (assert) {
		const TEST_ACCOUNT = {
			features: ["business_rules"]
		};
		stubCurrentAccount(TEST_ACCOUNT);
		stubLocations();
		overrideBusinessRulesApi(this.server);

		await renderComponent();
		await FormFields.autocompleteSelectMultipleWithoutSearch('customFields.lf_location_lookup', '0');
		await FormFields.selectSingle('status', '1');

		let locLookupField = await FormFields.getDataForField('customFields.lf_location_lookup', true);
		assert.equal(locLookupField.selected, 'America', "[Location lookup] field is selected with valid value");

		this.owner.destroy("service:current-account");
		this.owner.destroy("service:locations");
	});

	// 9
	test('Business rules - NonFormSchema fields validation - test', async function (assert) {
		const TEST_ACCOUNT = {
			features: ['business_rules', 'cmdb']
		};
		stubCurrentAccount(TEST_ACCOUNT);
		const currentUser = {
			privileges: ['view_ci']
		};
		stubCurrentUser(currentUser);
		overrideBusinessRulesApi(this.server);

		await renderComponent();
		assert.ok(NewTicket.hasAssociateAsset, "Associate asset link is visible by Default");
		await FormFields.selectSingle('status', '1');
		await NewTicket.save();
		assert.notOk(NewTicket.isFormValid, "Form has Business rules validation errors");
		assert.equal(document.querySelectorAll('[data-test-id="ticket-new-form-attach-files"] .field-required-error').length, 1, "Attachment field has required error")
		await NewTicket.dropAttachments('new attachment.png');
		assert.equal(NewTicket.attachmentsCount, 1);
		assert.equal(document.querySelectorAll('[data-test-id="ticket-new-form-attach-files"] .field-required-error').length, 0, "Attachment field error state has been updated")
		assert.notOk(NewTicket.hasAssociateAsset, "Associate asset link is not visible");

		this.owner.destroy("service:current-account");
		this.owner.destroy("service:locations");
	});

	// 10
	test('Business rules - Field required status functionality check with BR rule + required on closure combo  ', async function (assert) {
		const TEST_ACCOUNT = {
			features: ["business_rules"],
		};
		stubCurrentAccount(TEST_ACCOUNT);

		await renderComponent();

		assert.notOk(NewTicket.hasCustomNumberField, "Custom number field is hidden on load as per BR");

		await FormFields.selectSingle('urgency', '2');
		await settled();
		assert.ok(NewTicket.hasCustomNumberField, "Custom number field is visible on urgency change as per BR");
		
		await FormFields.selectSingle('status', '3');
		assert.ok(NewTicket.customNumberFieldIsRequired, "Custom number field is required on status change to 'Resolved' as per form fields config");

		await FormFields.selectSingle('status', '1');
		assert.notOk(NewTicket.customNumberFieldIsRequired, "Custom number field is not required on status change to 'Open' as per form fields config");

		await FormFields.selectSingle('category', '1');
		assert.ok(NewTicket.customNumberFieldIsRequired, "Custom number field is required on category change to 'Hardware' as per BR");

		await FormFields.selectSingle('status', '3');
		assert.ok(NewTicket.customNumberFieldIsRequired, "Custom number field is required on status change to 'Resolved' as per form fields config and and category is hardware as per BR");

		await FormFields.selectSingle('status', '1');
		assert.ok(NewTicket.customNumberFieldIsRequired, "Custom number field is still required on status change to 'Open' as per BR and status change to open did not affect it");

		this.owner.destroy("service:current-account");
	});

	test('Business rules - Verify execution in Problem New Form', async function (assert) {
		const enabledFeatures = {
			temp_features: ['itsm_problem_business_rule'],
			features: ['business_rules']
		};
		stubCurrentAccount(enabledFeatures);

		const momentService = this.owner.lookup('service:moment');
		const currentAccount = this.owner.lookup('service:current-account');
		this.set('config', {
			module: PROBLEM_MODULE_CONFIG.module,
			defaultSelectedOptions: PROBLEM_DEFAULT_SELECTED_OPTIONS(momentService),
			listView: 'problems.view',
			detailsView: MODULE_URLS.problems,
			fieldsMap: NEW_PROBLEM_FIELDS_MAP,
			fieldConfig: NEW_PROBLEM_FIELD_CONFIG(momentService, currentAccount),
			formTitle: 'fs.problems.new_problem'
		});
		this.server.get('/api/_/itil-business-rule/ws/:id/:module/configs/executor-configs', () => {
			return { business_rules: A(PROBLEM_BUSINESS_RULES) };
		});

		await renderComponent();

		// 1. Trigger BR
		await FormFields.selectSingle('status', '1');

		// 2. Verify: Priority mandatory, Impact disabled
		let priorityField = await FormFields.getDataForField('priority', true);
		assert.ok(priorityField.properties.required, 'Priority field is mandated when business rule is triggered');
		let impactField = await FormFields.getDataForField('impact', true);
		assert.notOk(impactField.properties.editable, 'Impact field is disabled when business rule is triggered');

		// 3. Reversal: BR reverses  
		await FormFields.selectSingle('status', '0');

		// 4. Verify: Priority optional, Impact enabled
		priorityField = await FormFields.getDataForField('priority', true);
		assert.notOk(priorityField.properties.required, 'Priority field is no longer mandated when business rule is reversed');
		impactField = await FormFields.getDataForField('impact', true);
		assert.ok(impactField.properties.editable, 'Impact field is enabled when business rule is reversed');
	});

	test('MSP_ENV: Business rules - location lookup field - test', async function (assert) {
		const TEST_ACCOUNT = {
			msp: true,
			features: ["business_rules"]
		};
		stubCurrentAccount(TEST_ACCOUNT);
		stubLocations();
		overrideBusinessRulesApi(this.server);

		this.server.get('/lookup_choices', () => ({
			results: [
				{ id: 1, name: 'Chennai'  },
				{ id: 2, name: 'Chennai 2' }
			  ]
		  })
		);

		await renderComponent();
		await FormFields.autocompleteSelectMultiple('customFields.lf_location_lookup', 'chennai', '0');
		await FormFields.selectSingle('status', '1');

		let locLookupField = await FormFields.getDataForField('customFields.lf_location_lookup', true);
		assert.equal(locLookupField.selected, 'Chennai', "[Location lookup] field is selected with valid value");

		this.owner.destroy("service:current-account");
		this.owner.destroy("service:locations");
	});

});

import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { fetchFieldsResponse, ticketFormFields } from 'freshservice/mirage/fixtures/tfs';
import { TRAINING_STATUS } from 'freshservice/constants/admin/tfs-constants';
import Response from "ember-cli-mirage/response";
import { settled } from '@ember/test-helpers';
import TfsPage from 'freshservice/tests/pages/components/admin/ticket-field-suggester'

module('Integration | Component | admin/freddy-configs/additional-configs/ticket-field-suggester', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks, { fs: { tfs: { config: {
		button: "Configure Fields",
		enabled: "Enabled",
		other_fields: "Other fields",
		enabled_limit_reached: "You’ve reached a limit of {count} fields for Freddy suggestions. Please review and disable a field to take this action.",
		training_status: {
			in_progress: {
				label: "Freddy’s learning",
				tooltip: "Freddy is analyzing your ticket data and will start autofilling this field once it identifies a clear pattern."
			},
			failed: {
				label: "No clear pattern detected",
				tooltip: "Freddy can’t detect a pattern due to too many dropdown values or even selection but will keep learning to improve suggestions."
			}
		}
	} } } });

	hooks.beforeEach(function () {
		this.currentAccount = this.owner.lookup('service:current-account');
		this.store = this.owner.lookup('service:store');
		this.flashMessages = this.owner.lookup('service:flash-messages');
		this.intl = this.owner.lookup('service:intl');
		set(this.currentAccount, 'accountData.temp_features', { mee_tfs_custom_fields: true, mee_tfs_v2_erm: true, mee_tfs_v2_ui_erm: true });
		set(this.currentAccount, 'accountData.freddy_configs', { is_tfs_enabled: true, ticket_field_suggester_feature: true });
		this.server.get('/api/_/ticket_form_fields', () => ticketFormFields);
	});

	test('it should render correct elements based on isTFSv2', async function(assert) {
		// Set up a scenario where isTFSv2 is false
		set(this.currentAccount, 'accountData.temp_features', { ...this.currentAccount.accountData.temp_features, mee_tfs_v2_ui_erm: false });
		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);

		assert.notOk(TfsPage.configureFieldsButton.isVisible, 'Config button renders for TFS v2');
		assert.ok(TfsPage.settingsLink.isVisible, 'Link does not render for TFS v2');

		// Set up a scenario where isTFSv2 is true
		set(this.currentAccount, 'accountData.temp_features', { ...this.currentAccount.accountData.temp_features, mee_tfs_v2_ui_erm: true });
		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);

		assert.notOk(TfsPage.settingsLink.isVisible, 'Settings link renders for non-TFS v2');
		assert.ok(TfsPage.configureFieldsButton.isVisible, 'Config button does not render for non-TFS v2');
	});

	test('it should toggle the configuration slider modal', async function(assert) {
		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);
		assert.notOk(TfsPage.configSlider.isVisible, 'Config slider modal is initially closed');

		await TfsPage.configureFieldsButton.click();
		assert.ok(TfsPage.configSlider.isVisible, 'Config slider modal opens on button click');

		await TfsPage.modalCloseButton.click();
		assert.notOk(TfsPage.configSlider.isVisible, 'Config slider modal closes on close button click');
	});

	test('it should display tabs with correct count', async function(assert) {
		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);
		await TfsPage.configureFieldsButton.click();

		assert.strictEqual(TfsPage.enabledTab.countAttribute, '3', 'Displays correct count attribute for enabled fields');
		assert.strictEqual(TfsPage.disabledTab.countAttribute, '5', 'Displays correct count attribute for disabled fields');
	});

	test('it should display correct count of fields in each tab', async function(assert) {
		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);
		await TfsPage.configureFieldsButton.click();

		assert.strictEqual(TfsPage.enabledFields.length, 3, 'Displays 3 fields in the enabled config pane');

		await TfsPage.disabledTab.click();

		assert.strictEqual(TfsPage.disabledFields.length, 5, 'Displays 5 fields in the disabled config pane');
	});

	test('it should render enabled empty state correctly', async function(assert) {
		const formattedFetchFieldsResponse = {
			...fetchFieldsResponse,
			fields: fetchFieldsResponse.fields.map(field => ({ ...field, checked: false })) // all false
		};
		this.server.get('/api/_/ticket_field_suggester/fetch_fields', () => {
			return formattedFetchFieldsResponse;
		});

		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);
		await TfsPage.configureFieldsButton.click();

		assert.ok(TfsPage.enabledEmptyState.isVisible, 'Empty state renders for enabled tab with no enabled fields');
	});

	test('it should not render enabled/disabled tab when all are enabled', async function(assert) {
		const formattedFetchFieldsResponse = {
			...fetchFieldsResponse,
			fields: fetchFieldsResponse.fields.map(field => ({ ...field, checked: true })) // all true
		};
		this.server.get('/api/_/ticket_field_suggester/fetch_fields', () => {
			return formattedFetchFieldsResponse;
		});

		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);
		await TfsPage.configureFieldsButton.click();

		assert.notOk(TfsPage.tabsContainer.isVisible, 'Enabled/Other fields tab should be hidden when all fields are enabled');
	});

	test('it should render correct training status tags and sorted correctly', async function (assert) {
		const formattedFetchFieldsResponse = {
			...fetchFieldsResponse,
			fields: fetchFieldsResponse.fields.map((field, index) => {
				if (index === 0) return { ...field, training_status: TRAINING_STATUS.IN_PROGRESS, checked: true };
				if (index === 1 || index === 2 || index === 3) return { ...field, training_status: TRAINING_STATUS.FAILED, checked: true }; // default nested field
				if (index === 4) return { ...field, training_status: TRAINING_STATUS.COMPLETED, checked: true };
				if (index === 7) return { ...field, training_status: TRAINING_STATUS.COMPLETED, checked: true }; // custom field
				return { ...field, checked: false };
			}),
		};
		this.server.get('/api/_/ticket_field_suggester/fetch_fields', () => formattedFetchFieldsResponse);
		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);
		await TfsPage.configureFieldsButton.click();

		assert.dom('.fields-container:nth-of-type(1) .training-status').doesNotExist("COMPLETED default field has no training status tag and is positioned first");
		assert.dom('.fields-container:nth-of-type(2) .training-status').hasText("Freddy’s learning", "IN_PROGRESS default field has correct training status label and is positioned second");
		assert.dom('.fields-container:nth-of-type(3) .training-status').hasText("No clear pattern detected", "FAILED default field has correct training status label and is positioned last");
		assert.dom('.fields-container:nth-of-type(4) .training-status').doesNotExist("COMPLETED custom field has no training status tag and is positioned after all default fields");
	});

	test('it should show warning when enabled field count exceeds limit', async function (assert) {
		const LIMIT = 2;
		let checkedCustomFields = 0;
		const formattedFetchFieldsResponse = {
			...fetchFieldsResponse,
			custom_fields_limit: LIMIT,
			fields: fetchFieldsResponse.fields.map(field => {
				if (!field.default_field && checkedCustomFields < LIMIT) {
					checkedCustomFields++;
					return { ...field, checked: true };
				}
				return { ...field, checked: false };
			})
		};
		this.server.get('/api/_/ticket_field_suggester/fetch_fields', () => formattedFetchFieldsResponse);

		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);
		await TfsPage.configureFieldsButton.click();
		await TfsPage.disabledTab.click();

		assert.ok(TfsPage.errorAlert.isVisible, 'Error alert shown when enabled field count exceeds the limit');
		assert.strictEqual(TfsPage.disabledCustomFieldInput.isDisabled, 'disabled', 'All custom fields are disabled when the limit is exceeded');
	});

	test('it should allow to toggle off an enabled field', async function(assert) {
		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);
		await TfsPage.configureFieldsButton.click();

		assert.ok(TfsPage.enabledFields[0].toggleSwitchChecked.isVisible, 'The toggle switch is initially in on state');

		await TfsPage.enabledFields[0].toggleSwitch.click();

		assert.ok(TfsPage.enabledFields[0].toggleSwitchUnchecked.isVisible, 'The toggle switch has been toggled off');
	});

	test('it should allow to toggle on a disabled field', async function(assert) {
		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);
		await TfsPage.configureFieldsButton.click();
		await TfsPage.disabledTab.click();

		assert.ok(TfsPage.disabledFields[0].toggleSwitchUnchecked.isVisible, 'The toggle switch is initially in off state');

		await TfsPage.disabledFields[0].toggleSwitch.click();

		assert.ok(TfsPage.disabledFields[0].toggleSwitchChecked.isVisible, 'The toggle switch has been toggled on');
	});

	test('it should revert to old state of toggle if API call is not successful', async function(assert) {
		this.server.put('/api/_/ticket_field_suggester/change_field_status', () => {
			return new Response(400, {}, { error: 'Invalid request' });
		});
		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);
		await click('[data-test-id="configure-fields-btn"]');

		assert.ok(TfsPage.enabledFields[0].toggleSwitchChecked.isVisible, 'The toggle switch is initially in on state');

		await TfsPage.enabledFields[0].toggleSwitch.click();

		assert.ok(TfsPage.enabledFields[0].toggleSwitchChecked.isVisible, 'The toggle switch is still toggled on');
	});

	test('it should handle tfsToggleEvent and updates the configuration button display', async function (assert) {
		await render(hbs`<Admin::FreddyConfigs::AdditionalConfigs::TicketFieldSuggester />`);

		assert.ok(TfsPage.configureFieldsButton.isVisible, 'Configuration button is initially displayed');

		// Dispatch a tfsToggleEvent with state set to false
		const toggleOffEvent = new CustomEvent('tfsToggleEvent', {
			detail: { state: false },
		});
		document.dispatchEvent(toggleOffEvent);
		await settled();

		assert.notOk(TfsPage.configureFieldsButton.isVisible, 'Configuration button is hidden when TFS is toggled off');

		// Dispatch a tfsToggleEvent with state set to true
		const toggleOnEvent = new CustomEvent('tfsToggleEvent', {
			detail: { state: true },
		});
		document.dispatchEvent(toggleOnEvent);
		await settled();

		assert.ok(TfsPage.configureFieldsButton.isVisible, 'Configuration button is displayed when TFS is toggled on');
	});

});

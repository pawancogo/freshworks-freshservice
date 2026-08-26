import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

import { TICKET_DETAILS_FIELDS_MAP, TICKET_EXCLUDED_FIELDS } from 'freshservice/constants/tickets/ticket-property';
import { TICKET_DETAILS_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/ticket';

import NewTicket from 'freshservice/tests/pages/components/module-tickets/new-ticket';
import translatePaths from 'freshservice/utils/translate-path-value';

module('Integration | Component | module-tickets/details/property-form - Business Rules', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks, {
		fs: {
			validation: {
				required: "This field can't be blank"
			}
		}
	});
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('users');
		this.server.loadFixtures('tickets');
		this.server.loadFixtures('requesters');
		this.server.loadFixtures('ticketFormFields');
	});

	hooks.after(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:store');
	});

	async function  renderComponent() {
		const mockTicket = await this.store.findRecord('ticket', 22);
		setProperties(this, {
			model: mockTicket,
			moduleConfig: {
				module: 'ticket',
				excludedFields: TICKET_EXCLUDED_FIELDS,
				fieldsMap: TICKET_DETAILS_FIELDS_MAP,
				fieldConfig: translatePaths(TICKET_DETAILS_FIELD_CONFIG, this.intl),
				editable: true,
			}
		});

		await render(hbs `
			<div class="tcpr-widgets">
			<AppComponents::TcprCommon::PropertyForm
			@config = {{this.moduleConfig}}
			@model = {{this.model}}
			@page = "ticket" />
			</div>`);
	}



	test('Tags field should be filled to submit the form ', async function(assert) {
		assert.expect(2);
		stubCurrentAccount({
			features: ['business_rules'],
		});
		let mandateTicketTagsBr = this.server.create('business-rule', {
			workspace_id: 1,
			condition_data: {
				all: [{
					name: 'status',
					value: 3,
					operator: 'is',
					evaluate_on: 'ticket'
				}]
			},
			action_data: {
				action: [{
					name: ['tags'],
					property: 'mandate'
				}]
			}
		});
		this.server.get('/api/_/ws/1/business_rules', () => {
			return {
				business_rules: [ mandateTicketTagsBr ],
				user: {}
			}
		});

		await renderComponent.bind(this)();

		const tagsField = find('[data-test-field-name="tags"]');
		const tagsFieldIsOptional = tagsField.querySelector('.form-field--errors') === null;
		assert.true(tagsFieldIsOptional, '[Tags] field is optional by default');

		await FormFields.selectSingle('status', '1');
		await NewTicket.save();
		const tagsValidationErrorTxt = tagsField.querySelector('.form-field--errors').innerText;
		const expectedValidationErrorTxt = this.intl.t("fs.validation.required");
		assert.equal(tagsValidationErrorTxt, expectedValidationErrorTxt, '[Tags] Expected required field error is present');
	});

	test('The field isBRExecuted should be true, when BR is empty ', async function(assert) {
		assert.expect(1);
		stubCurrentAccount({
			features: ['business_rules'],
		});

		this.server.get('/api/_/ws/1/business_rules', () => {
			return { business_rules: [], user: {} };
		});

		await renderComponent.bind(this)();
		assert.ok(this.model.isBRExecuted);
	});
});

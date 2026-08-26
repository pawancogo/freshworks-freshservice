import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import ticketFormFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import { getTicketFormFieldsPlaceholders } from 'freshservice/utils/ticket-details-util';

module('Unit | Utility | ticket-details-util', function (hooks) {
	setupTest(hooks);
	setupTranslations(hooks);

	const camelizeObject = (arrayOfObjects) => {
		return arrayOfObjects.map((obj) => {
			const camelizedObj = {};
			for (const key in obj) {
				if (obj.hasOwnProperty(key)) {
					const camelKey = key.replace(/_([a-z])/g, (_, letter) =>
						letter.toUpperCase()
					);
					camelizedObj[camelKey] = obj[key];
				}
			}
			return camelizedObj;
		});
	};

	test('it returns placeholders for ticket form fields', function (assert) {
		let extractedTicketFormFields = camelizeObject(
			ticketFormFields.slice(1, 2)
		);
		let extractedTicketLookupFields = camelizeObject(
			ticketFormFields.slice(ticketFormFields.length - 1)
		);
		let excludedTicketFormFields = ticketFormFields.slice(0, 1);
		let formFieldsResponse = {
			name: 'ticket_fields',
			label: this.intl.t('fs.common.placeholder.nav_tabs.ticket_fields'),
			placeholders: [
				{
					name: 'subject',
					label: 'Subject',
					lookupConfig: undefined,
					nestedFields: [],
					value: '{{ticket.subject}}',
				},
			],
		};
		let lookupFormFieldsResponse = {
			name: 'ticket_fields',
			label: this.intl.t('fs.common.placeholder.nav_tabs.ticket_fields'),
			placeholders: [
				{
					name: 'lf_location_lookup',
					label: 'location lookup field',
					lookupConfig: {
						data_source: 1,
						link: '/lookup_choices?field_name=lf_location_lookup_1&module=ticket',
					},
					nestedFields: [],
					value: '{{ticket.lf_location_lookup}}',
				},
			],
		};
		let formFieldsResult = getTicketFormFieldsPlaceholders(
			extractedTicketFormFields,
			this.intl
		);
		assert.deepEqual(
			formFieldsResult,
			formFieldsResponse,
			'return true if placeholders are created by ticket form fields'
		);
		let lookupFormFieldsResult = getTicketFormFieldsPlaceholders(
			extractedTicketLookupFields,
			this.intl
		);
		assert.deepEqual(
			lookupFormFieldsResult,
			lookupFormFieldsResponse,
			'return true if placeholders are created by ticket form fields with lookup config'
		);
		let excludedFormFieldsResult = getTicketFormFieldsPlaceholders(
			excludedTicketFormFields,
			this.intl
		);
		assert.deepEqual(
			excludedFormFieldsResult,
			undefined,
			'return true if ticket form fields are excluded'
		);
	});
});

import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import { setupMirage } from 'ember-cli-mirage/test-support';

import cannedResponsesWithDetails from 'freshservice/mirage/fixtures/canned-responses-with-details';
import defaultFormFields from 'freshservice/mirage/fixtures/default-form-fields';
import NewTicket from 'freshservice/tests/pages/components/module-tickets/new-ticket';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { MODULE_URLS } from 'freshservice/utils/common';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import {
	TICKET_EXCLUDED_FIELDS,
	TICKET_DEFAULT_SELECTED_OPTIONS,
	NEW_TICKET_FIELDS_MAP
} from 'freshservice/constants/tickets/new-ticket';
import { NEW_TICKET_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/ticket';

const MOCK_DATA = {
	newTicket: {
		attachment: 'new attachment.png'
	}
};

const renderComponent = async () => {
	await render(
		hbs`<UiComponents::CommonModule::NewForm @config={{this.config}} @buttonsTargetId="form-footer"/>`
	);

	await settled();
};

module('Integration | Component | ui-components/common-module/new-form - Attachments | Canned Response', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		const enabledFeatures = {
			temp_features: []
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
			ticket_fields: defaultFormFields
		}));
    });

	hooks.afterEach(async function() {
		window.localStorage.removeItem('storage:tickets/canned-response');
		resetStorages();
    });

    test('Should be able to attach files', async function (assert) {
		await renderComponent();
		await NewTicket.addAttachment(MOCK_DATA.newTicket.attachment);
		assert.equal(NewTicket.attachmentsCount, 1);
	});

	test('Should be able to attach files through drag and drop', async function (assert) {
		await renderComponent();
		await NewTicket.dropAttachments(MOCK_DATA.newTicket.attachment);
		assert.equal(NewTicket.attachmentsCount, 1);
	});

	test('Should be able to delete attached files', async function (assert) {
		await renderComponent();
		await NewTicket.addAttachment(MOCK_DATA.newTicket.attachment);
		assert.equal(NewTicket.attachmentsCount, 1);

		await NewTicket.removeAttachment.objectAt(0).deleteFile();
		assert.equal(NewTicket.attachmentsCount, 0);
	});

    test('Should be able to insert canned response', async function (assert) {
		await renderComponent();
		assert.ok(NewTicket.hasFroalaEditor);

		await NewTicket.openCannedResponseModal();
		assert.ok(NewTicket.hasCannedResponseModal);

		await NewTicket.insertCannedResponseContent();
		assert.equal(NewTicket.descriptionContent, cannedResponsesWithDetails[0].content);
	});

	test('Should be able to insert canned response with attachments', async function (assert) {
		await renderComponent();
		assert.ok(NewTicket.hasFroalaEditor);

		await NewTicket.openCannedResponseModal();
		assert.ok(NewTicket.hasCannedResponseModal);

		await NewTicket.insertCannedResponseWithAttachment.objectAt(1).click();
		assert.equal(NewTicket.descriptionContent, cannedResponsesWithDetails[1].content);
		assert.equal(NewTicket.attachmentsCount, 1);
	});

	test('Should be able to delete canned response attachments', async function (assert) {
		await renderComponent();
		await NewTicket.openCannedResponseModal();
		assert.ok(NewTicket.hasCannedResponseModal);

		await NewTicket.insertCannedResponseWithAttachment.objectAt(1).click();
		assert.equal(NewTicket.attachmentsCount, 1);

		await NewTicket.removeAttachment.objectAt(0).deleteFile();
		assert.equal(NewTicket.attachmentsCount, 0);
	});
});

import { module, test } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupWindowMock } from 'ember-window-mock';
import CLIENT from 'freshservice/mirage/fixtures/clients/client2';
import DefaultClient from 'freshservice/mirage/fixtures/clients/defaultClient';
import MSPClient3 from 'freshservice/mirage/fixtures/clients/mspClient3';
import NewClientPage from 'freshservice/tests/pages/components/module-clients/new-client';
import Details from 'freshservice/tests/pages/components/module-clients/details';
import { visit, currentURL, find } from '@ember/test-helpers';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';

const TEST_ACCOUNT = {
	temp_features: [],
	msp: true,
};

module('Acceptance | module-clients/edit-client', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser({
			privileges: ['view_workspace', 'manage_workspace']
		});
		this.server.get('/api/_/workspaces/:id', (schema, request) => {
			const { id } = request.params;
			console.log('request', request);
			let workspace = null;
			if(id == 2) {
				workspace = DefaultClient;
			}
			else if(id == 3) {
				workspace = MSPClient3;
			}
			else {
				workspace = CLIENT;
			}
			return {
				workspace: workspace
			};
		});
		this.server.put('/api/_/workspaces/:id', (schema, request) => {
			const parsedRequestBody = JSON.parse(request.requestBody);
			const parsedBody = deepCloneNestedObject(CLIENT);
			parsedBody.metadata.primary_contact.first_name =
				parsedRequestBody.workspace.metadata.primary_contact.first_name;
			['decimal', 'testparag', 'url'].forEach((field) => {
				parsedBody.metadata.custom_fields[field] = parsedRequestBody.workspace.metadata.custom_fields[field];
			});
			const workspace = parsedBody.workspace;
			return workspace;
		});
	});

	test('MSP_ENV: visit details page and is able to edit client', async function (assert) {
		const successToasterSpy = spyFlashMessage('success');
		await visit('/clients/4');
		assert.equal(
			currentURL(),
			'/clients/4?current_tab=details',
			'user is on the new client page'
		);
		await Details.editClientBtn();
		assert.equal(
			Details.editClientFormTitle,
			this.intl.t('fs.clients.edit_client'),
			'Edit client form title is displayed'
		);

		let primaryContactFirstName = await find(
			'[data-test-field-name="pCFirstName"] input'
		).value;
		assert.equal(
			primaryContactFirstName,
			'Amithab',
			'Primary contact first name is displayed'
		);

		assert.ok(
			NewClientPage.isSubmitClientDisabled,
			'Submit button is disabled'
		);
		await NewClientPage.fillPrimaryContactFirstName('Test');

		assert.notOk(
			NewClientPage.isSubmitClientDisabled,
			'Submit button is enabled'
		);

		primaryContactFirstName = await find(
			'[data-test-field-name="pCFirstName"] input'
		).value;
		assert.equal(
			primaryContactFirstName,
			'Test',
			'Primary contact first name is displayed'
		);

		await NewClientPage.cancelClient();

		await Details.editClientBtn();
		assert.notOk(NewClientPage.isClientNameDisabled, 'Client name field is not disabled');
		assert.notOk(NewClientPage.isEmailDomainDisabled, 'Email domain field is not disabled');
		// value is reset back
		assert.ok(
			NewClientPage.isSubmitClientDisabled,
			'Submit button is disabled'
		);

		primaryContactFirstName = await find(
			'[data-test-field-name="pCFirstName"] input'
		).value;
		assert.equal(
			primaryContactFirstName,
			'Amithab',
			'Primary contact first name is displayed'
		);

		// assert that portal value is present
		assert.equal(
			NewClientPage.supportPortalText,
			'ABC Portal (mainportal.account.com)',
			'Portal value is present'
		);
		
		await NewClientPage.fillPrimaryContactFirstName('Amithab2');
		await NewClientPage.fillTestParag('abc');
		await NewClientPage.clickSupportPortalClear();
		assert.equal(
			NewClientPage.supportPortalMessageText,
			this.intl.t('fs.clients.map_support_portal.warning_message', {
				domain: 'ABC Portal',
			}),
			'Portal message is displayed'
		);
		await this.server.create('portal', { id: 2, name: 'Test portal', portal_url: 'test.account.com' });
		// change the portal to another portal
		await FormUtils.autocompleteSelectMultiple('portal', 'Test portal', 0);
		assert.equal(
			NewClientPage.supportPortalText,
			'Test portal (test.account.com)',
			'Portal value is present'
		);
		await NewClientPage.fillUrlField('');
		await NewClientPage.fillDecimalField('');
		await NewClientPage.createClient();
		assert.ok(
			successToasterSpy.calledOnceWithExactly(
				this.intl.t('fs.clients.flash_message.updation_success', {
					module: this.intl.t("fs.modules.client"),
					moduleName: 'client'
				})
			),
			'client updated successfully'
		);
	});

	test('MSP_ENV: for a default client, client name, email domains, portal field is read-only and no portal is selected', async function (assert) {
		assert.expect(4);
		await visit('/clients/2');
		await Details.editClientBtn();
		assert.ok(NewClientPage.isClientNameDisabled, 'Client name field is disabled');
		assert.ok(NewClientPage.isEmailDomainDisabled, 'Email domain field is disabled');
		assert.equal(NewClientPage.supportPortalPlaceholder, this.intl.t('fs.common.none'), 'Portal value is not present');
		assert.equal(
			NewClientPage.supportPortalTriggerDisabled,
			'true',
			'Portal field is disabled for MSP Client with dedicated default portal'
		);
	});

	test('MSP_ENV: for a MSP Client, portal field is read-only if it is default and dedicated', async function (assert) {
		assert.expect(5);
		await visit('/clients/3');
		await Details.editClientBtn();
		assert.notOk(NewClientPage.isClientNameDisabled, 'Client name field is not disabled');
		assert.notOk(NewClientPage.isEmailDomainDisabled, 'Email domain field is not disabled');
		assert.equal(
			NewClientPage.supportPortalText,
			'dineshkhatri3 (https://dineshkhatri3.freshservice-dev.com)',
			'Portal value is present'
		);
		assert.equal(
			NewClientPage.supportPortalTriggerDisabled,
			'true',
			'Portal field is disabled for MSP Client with dedicated default portal'
		);
		assert.equal(
			NewClientPage.supportPortalMessageText,
			this.intl.t('fs.clients.map_support_portal.default_portal_mapped_info', {
				name: 'dineshkhatri3',
			}),
			'Default dedicated Portal message is displayed'
		);
	});

	test('MSP_ENV: for a MSP Client, portal field is editable but no clearable if not default or dedicated', async function (assert) {
		assert.expect(4);
		this.server.get('/api/_/workspaces/:id', () => {
			const workspace = deepCloneNestedObject(MSPClient3);
			workspace.metadata.support_portal.workspaces_count = 2; // simulating MSP client non dedicated portal (eg: same portal assigned to different clients)
			return { workspace: workspace };
		});
		await visit('/clients/3');
		await Details.editClientBtn();
		assert.notOk(NewClientPage.isClientNameDisabled, 'Client name field is not disabled');
		assert.notOk(NewClientPage.isEmailDomainDisabled, 'Email domain field is not disabled');
		assert.notOk(NewClientPage.isSupportPortalClearPresent, 'Portal clear button is not present');
		assert.equal(
			NewClientPage.supportPortalTriggerDisabled,
			undefined,
			'Portal field is not disabled'
		);
	});
});

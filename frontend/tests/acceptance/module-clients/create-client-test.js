import { module, test } from 'qunit';
import { visit, currentURL, waitFor } from '@ember/test-helpers';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import NewClientPage, {
	clientFieldsPrefix,
} from 'freshservice/tests/pages/components/module-clients/new-client';
import ClientImageField from 'freshservice/tests/pages/components/module-clients/client-image-field';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';
import { setupWindowMock } from 'ember-window-mock';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import CLIENT from 'freshservice/mirage/fixtures/clients/client';
import Response from "ember-cli-mirage/response";
import { createImageBlob } from 'freshservice/tests/pages/components/utils/other-utils';

const TEST_ACCOUNT = {
	temp_features: [],
	msp: true,
};

const FAILED_USER_NAME = 'Test user';

const CUSTOM_MIN_LENGTH_VAL_MESSAGE =
	'This field is too short (minimum is 2 characters)';

module('Acceptance | module-clients/create-client', function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupWindowMock(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser({
			privileges: ['view_workspace']
		});
		this.server.post('/api/_/workspaces', (schema, request) => {
			const parsedBody = JSON.parse(request.requestBody);
			if (parsedBody.workspace.name === FAILED_USER_NAME) {
				return new Response(
					409,
					{},
					{
						description: 'Validation failed',
						errors: [
							{
								field: 'name',
								message: 'Client name already exists. Enter a unique name.',
								code: 'duplicate_value',
							},
						],
					}
				);
			}
			if (parsedBody.workspace.name === 'Test User 1') {
				return new Response(
					400,
					{},
					{
						description: 'Validation failed',
						errors: [
							{
								field: 'metadata.email_domains',
								message: 'Remove email domains of the super admins: freshworks.com',
								code: 'invalid_value',
							},
						],
					}
				);
			}
			const response = schema.create('workspace', {});
			const workspace = parsedBody.workspace;
			workspace.id = response.id;
			workspace.metadata.location.id = response.id;
			return workspace;
		});
		// @aravindhs detail page
		this.server.get('/api/_/workspaces/:id', () => {
			return {
				workspace: CLIENT
			}
		});
	});

	test('visiting create new client page and creating a client succesfully lands on client details', async function (assert) {
		const successToasterSpy = spyFlashMessage('success');
		const dangerToasterSpy = spyFlashMessage('danger');

		await visit('/clients/new');
		// assert that the user is on the new client page
		assert.equal(
			currentURL(),
			'/clients/new',
			'user is on the new client page'
		);
		assert.equal(
			NewClientPage.formTitle,
			this.intl.t('fs.clients.create_client'),
			'title is correct'
		);
		assert.ok(NewClientPage.isSubmitPresent, 'submit button is present');

		assert.notOk(NewClientPage.isClientNameDisabled, 'Client name field is not disabled');
		assert.notOk(NewClientPage.isEmailDomainDisabled, 'Email domain field is not disabled');
		// fill client name
		assert.notOk(NewClientPage.clientName_hasError, 'client name has no error');
		assert.notOk(
			NewClientPage.clientState_hasError,
			'client state has no error'
		);
		assert.notOk(
			NewClientPage.primaryContactFirstName_hasError,
			'primary contact first name has no error'
		);
		assert.notOk(
			NewClientPage.primaryContactLastName_hasError,
			'primary contact last name has no error'
		);
		assert.notOk(
			NewClientPage.primaryContactEmail_hasError,
			'primary contact email has no error'
		);
		assert.notOk(
			NewClientPage.locationName_hasError,
			'location name has no error'
		);
		// trigger frontend validation
		await NewClientPage.createClient();
		assert.ok(NewClientPage.clientName_hasError, 'client name has error');
		assert.ok(NewClientPage.clientState_hasError, 'client state has error');
		assert.ok(
			NewClientPage.primaryContactFirstName_hasError,
			'primary contact first name has error'
		);
		assert.ok(
			NewClientPage.primaryContactLastName_hasError,
			'primary contact last name has error'
		);
		assert.ok(
			NewClientPage.primaryContactEmail_hasError,
			'primary contact email has error'
		);
		assert.ok(NewClientPage.locationName_hasError, 'location name has error');

		// file client details
		await NewClientPage.fillClientName('T');
		await FormUtils.selectSingle('state', 1, clientFieldsPrefix);
		await NewClientPage.fillPrimaryContactFirstName('Test');
		await NewClientPage.fillPrimaryContactLastName('User');
		await NewClientPage.fillPrimaryContactEmail('test');
		await NewClientPage.fillLocationName('Test Location');
		await FormUtils.autocompleteSelectMultiple('domain', 'abc.com', 'abc.com');
		await FormUtils.autocompleteSelectMultiple('portal', 'test', 0);

		const image = await createImageBlob(100, 100);
		await ClientImageField.touchClientImage(image, 'image/png');
		await waitFor('.client-image-upload-modal', { timeout: 5000 });

		assert.equal(ClientImageField.headerText, this.intl.t('fs.clients.image_field.modal.title'), 'Shows the right heading of image upload modal');
		await ClientImageField.submitAction();

		await NewClientPage.createClient();
		// error for name and invalid email
		assert.equal(
			NewClientPage.clientName_error,
			CUSTOM_MIN_LENGTH_VAL_MESSAGE,
			'client min length is 2'
		);
		assert.equal(
			NewClientPage.primaryContactEmail_error,
			this.intl.t('fs.validation.invalid_email'),
			'primary contact email is invalid'
		);

		await NewClientPage.fillClientName(FAILED_USER_NAME);
		await NewClientPage.fillPrimaryContactEmail('test@gmail.com');

		await NewClientPage.createClient();
		assert.equal(
			NewClientPage.testParag_error,
			"This field can't be blank",
			'mandatory custom field is not filled'
		)
		await NewClientPage.fillTestParag('abc');
		await NewClientPage.createClient();
		assert.ok(
			dangerToasterSpy.calledOnceWithExactly(
				'Client name already exists. Enter a unique name.', {
					htmlSafe: true
				}
			),
			'client creation failed'
		)

		await NewClientPage.fillClientName('Test User 1');
		await NewClientPage.createClient();
		assert.ok(
			NewClientPage.emailDomain_hasError,
			'Email Domain has error'
		);

		await NewClientPage.fillClientName('Random McRandom');
		await NewClientPage.createClient();

		assert.ok(
			successToasterSpy.calledOnceWithExactly(
				this.intl.t('fs.clients.flash_message.creation_success', {
					module: this.intl.t("fs.modules.client"),
					moduleName: 'client'
				})
			),
			'client created successfully'
		);
		assert.equal(
			currentURL(),
			'/clients/1?current_tab=details',
			'user is on the new client page'
		);
	});

	test('visiting create new client page and clicking on cancel redirects to view page', async function (assert) {
		await visit('/clients/new');
		// assert that the user is on the new client page
		assert.equal(
			currentURL(),
			'/clients/new',
			'user is on the new client page'
		);
		assert.equal(
			NewClientPage.formTitle,
			this.intl.t('fs.clients.create_client'),
			'title is correct'
		);
		// click on cancel
		await NewClientPage.cancelClient();
		// assert that the user is redirected to the view page
		assert.equal(
			currentURL(),
			'/clients/view/all?order_by=created_at&order_type=desc',
			'user is on the new client page'
		);
	});

	test('visiting create new client page without msp access redirects them to dashboard with warning', async function (assert) {
		stubCurrentAccount({ msp: false });
		stubCurrentUser({
			privileges: ['']
		});
		const dangerToasterSpy = spyFlashMessage('danger');
		await visit('/clients/new');
		assert.ok(
			dangerToasterSpy.calledWith(
				this.intl.t('fs.errors.not_allowed')
			),
			'warning message is displayed'
		);
		assert.equal(
			currentURL(),
			'/dashboard/default',
			'user is redirected to dashboard'
		);
	});
});

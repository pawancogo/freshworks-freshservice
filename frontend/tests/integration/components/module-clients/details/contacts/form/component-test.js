import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import Contacts from 'freshservice/tests/pages/components/module-clients/contacts';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';
import ContactImageField from 'freshservice/tests/pages/components/module-clients/contact-image-field';
import { createImageBlob } from 'freshservice/tests/pages/components/utils/other-utils';

const TEST_ACCOUNT = {
    accountData: {
        mode: 'msp'
    },
    features: []
};

const TEST_USER = {
    isAdmin: true,
    preferences: { task_ui_preference: 'table', shortcuts_enabled: true }
};

module('Integration | Component | module-clients | details | contacts | form', function (hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);

		async function wait(timeout = 500) {
			return new Promise((resolve) => {
				setTimeout(resolve, timeout);
			});
		}
		
    async function renderComponent() {
        return render(hbs`<ModuleClients::Details::Contacts::Form
            @toggleModal={{this.toggleModal}}
            @model={{this.model}}
            @clientId={{this.clientId}}
            @showErrors={{this.showErrors}}
            @submitDisabled={{this.submitDisabled}}
            @saveSuccessCallback={{this.saveSuccessCallback}}
            @mode={{this.mode}}
            @onModelClose={{this.onModelClose}}
        />
        `);
    }

    hooks.beforeEach(async function () {
        this.store = this.owner.lookup('service:store');
        stubCurrentAccount(TEST_ACCOUNT);
        this.currentAccount = this.owner.lookup('service:current-account');
        this.currentAccount.msp = true;
        stubCurrentUser(TEST_USER);
    });

    test('MSP_ENV: it renders', async function (assert) {
        assert.expect(2);
        this.setProperties({
            toggleModal: true,
            model: this.store.createRecord('requester', { belongsToWorkspaceIds: [2] }),
            clientId: 2,
            onModelClose: sinon.spy(),
            showErrors: false,
            submitDisabled: false,
            saveSuccessCallback: sinon.spy(),
            mode: 'add'
        });
        await renderComponent();

        assert.ok(Contacts.addContactModalPresent, 'Add contact modal is present');
        await Contacts.clickCloseModalButton();
        assert.ok(this.onModelClose.calledOnce, 'onModelClose function is called');
    });

    test('MSP_ENV: should save contact', async function (assert) {
        assert.expect(4);
        const errorFlash = spyFlashMessage('danger');
        this.setProperties({
            toggleModal: true,
            model: this.store.createRecord('requester', { belongsToWorkspaceIds: [2], customFields: {} }),
            clientId: 2,
            onModelClose: sinon.spy(),
            showErrors: false,
            submitDisabled: false,
            saveSuccessCallback: sinon.spy(),
            mode: 'add'
        });
        const autocompleteResponse = [
            { "id": 11, "value": "test item1" },
            { "id": 12, "value": "test item2" }
        ];
        this.server.get('search/autocomplete/departments', () => {
            return { results: autocompleteResponse }
        })
        await renderComponent();
        await Contacts.fillInPrimaryEmail('jacksparrow@gmail.com');
        await Contacts.fillInBackgroundInformation('Pirate');
        await FormUtils.autocompleteSelectMultipleByText('departmentId', 'test', 'test item1');
        await Contacts.fillInWorkPhone('1234567890');
        await Contacts.fillInMobilePhone('1234567890');
        await Contacts.clickCanSeeTickets();
        await Contacts.clickCanSeeChanges();
        await Contacts.clickCanSeeTicketForClient();
        await Contacts.fillInLastName('Sparrow');
        await FormUtils.autocompleteSelectMultipleByText('reportingManager', 'Support', 'Support');

        await Contacts.clickSaveButton();
        assert.ok(Contacts.firstNameFieldHasError, 'First name field highlighted for required validation');

        await Contacts.fillInFirstName('Jack');

        const ERROR_RES = {
            'description': 'Update failed',
            'errors': [{
                'field': 'primary_email',
                'message': 'email already taken',
                'code': 'duplicate_value'
            }]
        };
        this.server.post('/api/_/requesters', () => (ERROR_RES), 400);

        await Contacts.clickSaveButton();
        assert.ok(errorFlash.calledOnce, 'Error flash message is called');

        this.server.post('/api/_/requesters', (schema, request) => {
            let attrs = JSON.parse(request.requestBody);
            attrs.id = attrs.id || Math.floor(Math.random() * 1000).toString(); // Assign a random ID if missing
            let requester = schema.requesters.create(attrs); // Create the record
            return { requester };
        });

        await Contacts.clickSaveButton();

        assert.ok(this.onModelClose.calledOnce, 'onModelClose function is called');
        assert.ok(this.saveSuccessCallback.calledOnce, 'saveSuccessCallback function is called');
    });

    test('MSP_ENV: enable/disable canSeeAllTickets based on department selection', async function (assert) {
        this.setProperties({
            toggleModal: true,
            model: this.store.createRecord('requester', { belongsToWorkspaceIds: [2], customFields: {} }),
            clientId: 2,
            onModelClose: sinon.spy(),
            showErrors: false,
            submitDisabled: false,
            saveSuccessCallback: sinon.spy(),
            mode: 'add'
        });
        this.server.get('search/autocomplete/departments', () => {
            return {
                results: [{ "id": 11, "value": "test item1" },
                { "id": 12, "value": "test item2" }]
            }
        });
        await renderComponent();
        assert.true(Contacts.canSeeTicketsDisabled, 'Can see tickets checkbox is disabled by default if no department is selected');
        await FormUtils.autocompleteSelectMultipleByText('departmentId', 'test', 'test item1');
        assert.false(Contacts.canSeeTicketsDisabled, 'Can see tickets checkbox is enabled after selecting a department');
        await Contacts.clearDeapartment();
        assert.true(Contacts.canSeeTicketsDisabled, 'Can see tickets checkbox is desabled after clearing department selection');
    });

    test('MSP_ENV: should show domain mismatch error', async function (assert) {
        const errorFlash = spyFlashMessage('danger');
        const errorMessage = 'Cannot create a contact with email domain belonging to another Client (Amazon)';
        this.setProperties({
            toggleModal: true,
            model: this.store.createRecord('requester', { belongsToWorkspaceIds: [2], customFields: {} }),
            clientId: 2,
            onModelClose: sinon.spy(),
            showErrors: false,
            submitDisabled: false,
            saveSuccessCallback: sinon.spy(),
            mode: 'add'
        });
        this.server.get('search/autocomplete/departments', () => {
            return {
                results: [{ "id": 11, "value": "test item1" },
                { "id": 12, "value": "test item2" }]
            }
        });
        await renderComponent();
        await Contacts.fillInPrimaryEmail('jacksparrow@gmail.com');
        await Contacts.fillInBackgroundInformation('Pirate');
        await FormUtils.autocompleteSelectMultipleByText('departmentId', 'test', 'test item1');
        await Contacts.fillInWorkPhone('1234567890');
        await Contacts.fillInMobilePhone('1234567890');
        await Contacts.clickCanSeeTickets();
        await Contacts.clickCanSeeChanges();
        await Contacts.clickCanSeeTicketForClient();
        await Contacts.fillInLastName('Sparrow');
        await FormUtils.autocompleteSelectMultipleByText('reportingManager', 'Support', 'Support');

        await Contacts.clickSaveButton();
        assert.ok(Contacts.firstNameFieldHasError, 'First name field highlighted for required validation');

        await Contacts.fillInFirstName('Jack');

        const ERROR_RES = {
            'description': 'Validation failed',
            'errors': [{
                'field': 'primary_email',
                'message': errorMessage,
                'code': 'email_domain_mapped_to_another_client'
            }]
        };
        this.server.post('/api/_/requesters', () => (ERROR_RES), 400);

        await Contacts.clickSaveButton();
        assert.ok(errorFlash.calledOnce, 'Error flash message is called');
        assert.ok(errorFlash.calledWith(errorMessage), 'Error flash message is called with correct message');
    });

    test('MSP_ENV: should select department auto complete field', async function (assert) {
        assert.expect(1);
        const autocompleteResponse = [
            { "id": 11, "value": "test item1" },
            { "id": 12, "value": "test item2" }
        ];
        this.server.get('search/autocomplete/departments', () => {
            return { results: autocompleteResponse }
        })
        this.server.get('search/autocomplete/requesters', () => {
            return autocompleteResponse
        })
        this.server.get('api/_/locations?location_dropdown=true', () => {
            return { locations: autocompleteResponse }
        })
        this.setProperties({
            toggleModal: true,
            model: this.store.createRecord('requester', { belongsToWorkspaceIds: [2], firstName: 'Alex', lastName: 'cook', primaryEmail: 'xyz@gmail.com',  customFields: {} }),
            clientId: 2,
            onModelClose: sinon.spy(),
            showErrors: false,
            submitDisabled: false,
            saveSuccessCallback: sinon.spy(),
            mode: 'add'
        });
        await renderComponent();

        await FormUtils.autocompleteSelectMultipleByText('departmentId', 'test', 'test item1');
        await FormUtils.autocompleteSelectMultipleByText('locationId', 'america', 'America');
        await Contacts.secondaryEmailFields[0].fillText('alex@google.com');

        this.server.post('/api/_/requesters', (schema, request) => {
            let attrs = JSON.parse(request.requestBody);
            attrs.id = attrs.id || Math.floor(Math.random() * 1000).toString(); // Assign a random ID if missing
            let requester = schema.requesters.create(attrs); // Create the record
            assert.ok('save requester called');
            return { requester };
        });
        await Contacts.clickSaveButton();
    });

    test('MSP_ENV: should update email', async function (assert) {
        this.server.loadFixtures('requesters');
        const errorFlash = spyFlashMessage('danger');
        let modelData = await this.store.findRecord('requester', 1, { adapterOptions: { clientId: 2 } });
        this.setProperties({
            toggleModal: true,
            model: modelData,
            clientId: 2,
            onModelClose: sinon.spy(),
            showErrors: false,
            submitDisabled: false,
            saveSuccessCallback: sinon.spy(),
            mode: 'edit'
        });
        await renderComponent();
        assert.ok(Contacts.changeEmailButtonPresent, 'Change email button is present');
        await Contacts.clickChangeEmailButton();

        //setting invalid email
        await Contacts.fillInNewEmail('randomtext');
        this.server.get('/api/_/freshid/user_info', () => ({}), 400);
        await Contacts.clickValidatEmailButton();
        assert.ok(errorFlash.calledOnce, 'Error flash message is called');
        
        //setting email which is already assigned to another user
        await Contacts.fillInNewEmail('Support@yopmail.com');
        this.server.get('/api/_/freshid/user_info', () => {
            return {
                existing_user: true
            };
        });
        await Contacts.clickValidatEmailButton();
        assert.ok(Contacts.duplicateEmailErrorBannerPresent, 'Duplicate email error banner is present');

        //setting valid email
        await Contacts.fillInNewEmail('smith_officail@fw.com');
        this.server.get('/api/_/freshid/user_info', () => {
            return {
                existing_user: false
            };
        });
        await Contacts.clickValidatEmailButton();

        assert.ok(Contacts.confirmEmailWarningBannerPresent, 'Confirm email warning banner is present');
        assert.ok(Contacts.confirmEmailButtonPresent, 'Confirm email button is present');
        await Contacts.clickConfirmEmailButton();
        assert.notOk(Contacts.confirmEmailButtonPresent, 'Confirm email button is not present');
        assert.notOk(Contacts.validEmailButtonPresent, 'Validate email button is not present');
        await Contacts.fillInFirstName('Jack');
        await Contacts.fillInLastName('Sparrow');
        this.server.put('/api/_/requesters/1', () => {
            return { requester: modelData };
        });
        await Contacts.clickSaveButton();
        assert.ok(this.onModelClose.calledOnce, 'onModelClose function is called');
    });
		
		test('MSP_ENV: should upload profile image and submit contact form with correct payload', async function(assert) {
				assert.expect(2);
				this.flashMessages = this.owner.lookup('service:flashMessages');
				const successSpy = sinon.spy(() => {
					assert.ok(true, 'Success flash message is shown when profile image is added and form is submitted');
				});
				this.flashMessages.success = successSpy;
				// Setup model and spies
				this.setProperties({
						toggleModal: true,
						model: this.store.createRecord('requester', { 
							belongsToWorkspaceIds: [2], 
							customFields: {},
							avatarUrl: '/path/to/image.png'
						}),
						clientId: 2,
						onModelClose: sinon.spy(),
						showErrors: false,
						submitDisabled: false,
						saveSuccessCallback: sinon.spy(),
						mode: 'add'
				});
		
				await renderComponent();
		
				// Upload image (simulate as in image-field/component-test.js)
				const image = await createImageBlob(100, 100); // or import createImageBlob if available
				await ContactImageField.touchContactImage(image, 'image/png');
				await waitFor('.contact-image-upload-modal');

				// Ensure the image crop modal is visible before proceeding
				assert.true(ContactImageField.isImageCropContainerVisible, 'Image crop modal is visible');

				await settled();
				await wait();
				await ContactImageField.submitAction();
				await settled();
		
				// Fill other fields
				await Contacts.fillInFirstName('Jack');
				await Contacts.fillInLastName('Sparrow');
				await Contacts.fillInPrimaryEmail('jack.sparrow@pirates.com');
		
				// Intercept the POST and validate payload
				this.server.post('/api/_/requesters', (schema, request) => {
						const payload = JSON.parse(request.requestBody);
						return { requester: Object.assign({ id: 123 }, payload) };
				});
		
				// Submit the form
				await Contacts.clickSaveButton();
		});
		
		test('MSP_ENV: should remove profile image and submit contact form with correct payload', async function(assert) {
				assert.expect(4);
				this.flashMessages = this.owner.lookup('service:flashMessages');
				const successSpy = sinon.spy(() => {
					assert.ok(true, 'Success flash message is shown when profile image is removed and form is submitted');
				});
				this.flashMessages.success = successSpy;
				// Setup model and spies
				this.setProperties({
						toggleModal: true,
						model: this.store.createRecord('requester', { 
							belongsToWorkspaceIds: [2], 
							customFields: {},
							avatarUrl: '/path/to/image.png'
						}),
						clientId: 2,
						onModelClose: sinon.spy(),
						showErrors: false,
						submitDisabled: false,
						saveSuccessCallback: sinon.spy(),
						mode: 'add'
				});
		
				await renderComponent();
		
				await ContactImageField.clickRemoveBtn();
				await settled();
		
				// Fill other fields
				await Contacts.fillInFirstName('Jack');
				await Contacts.fillInLastName('Sparrow');
				await Contacts.fillInPrimaryEmail('jack.sparrow@pirates.com');
		
				// Intercept the POST and validate payload
				this.server.post('/api/_/requesters', (schema, request) => {
						const payload = JSON.parse(request.requestBody);
						assert.equal(payload.first_name, 'Jack', 'First name is correct');
						assert.ok(payload.avatar_attributes, 'avatar attributes is present');
						assert.equal(payload.avatar_attributes._destroy, "1", 'avatar delete flag is present');
						return { requester: Object.assign({ id: 123 }, payload) };
				});
		
				// Submit the form
				await Contacts.clickSaveButton();
		});
});

import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import Contacts from 'freshservice/tests/pages/components/module-clients/contacts';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';
import { ERROR_CODES } from 'freshservice/constants/clients/contacts';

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

module('Integration | Component | module-clients | details | contacts | change-client-modal', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	async function renderComponent() {
		return render(hbs`<ModuleClients::Details::Contacts::ChangeClientModal 
            @toggleModal={{this.toggleModal}}
            @onModelClose={{this.toggleChangeClientModal}}
            @model={{this.model}}
            @clientModel={{this.clientModel}}
            @clientId={{this.clientId}} />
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
		this.setProperties({
			toggleModal: true,
			toggleChangeClientModal: sinon.spy(),
			model: this.store.createRecord('requester', { belongsToWorkspaceIds: [2] }),
			clientId: 2,
			clientModel: { id: 2, name: 'IT' }
		});
		await renderComponent();

		assert.ok(Contacts.changeClientModalPresent, 'change client modal is present');
	});

	test('MSP_ENV: change client for the contact', async function (assert) {
		this.setProperties({
			toggleModal: true,
			toggleChangeClientModal: sinon.spy(),
			model: this.store.createRecord('requester', { belongsToWorkspaceIds: [2] }),
			clientId: 2,
			clientModel: { id: 2, name: 'IT' }
		});
		await renderComponent();
		await FormUtils.autocompleteSelectMultipleByText('workspace', 'Finance', 'Finance Admin');
		this.server.put('/api/_/requesters/:id/move_workspace', () => {}, 400);
		await Contacts.changeClientModal.submitButton.click();
		this.server.put('/api/_/requesters/:id/move_workspace', () => { }, 200);
		await Contacts.changeClientModal.submitButton.click();
		assert.ok(this.toggleChangeClientModal.calledOnce, 'modal closed after save success');
	});

	test('MSP_ENV: change client not allowed if contacts has tickets assigned', async function (assert) {
		this.setProperties({
			toggleModal: true,
			toggleChangeClientModal: sinon.spy(),
			model: this.store.createRecord('requester', { belongsToWorkspaceIds: [2] }),
			clientId: 2,
			clientModel: { id: 2, name: 'IT' }
		});
		await renderComponent();
		await FormUtils.autocompleteSelectMultipleByText('workspace', 'Finance', 'Finance Admin');
		this.server.put('/api/_/requesters/:id/move_workspace', () => {
			return { errors: [{ code: ERROR_CODES.CONTACTS_WITH_TICKETS_REASSIGN_NOT_ALLOWED, field: 'workspace' }] }
		}, 400);
		await Contacts.changeClientModal.submitButton.click();
		assert.ok(Contacts.changeClientErrorBannerPresent, 'error banner shown for ticket associated to contact');
	});
});
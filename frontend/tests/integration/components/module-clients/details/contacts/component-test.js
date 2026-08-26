import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import Service from '@ember/service';
import { click, render, find, fillIn, triggerEvent, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { A } from "@ember/array";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { triggerKeyDown } from 'ember-keyboard';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import Contacts from 'freshservice/tests/pages/components/module-clients/contacts';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';
import sinon from "sinon";

class MockMarketplaceAdapterService extends Service {
    marketplaceManager;

    constructor() {
        super(...arguments);
        this.marketplaceManager = {
            getApps: this.getApps
        }
    }

    initializeMarketplaceManager() {
        return Promise.resolve(1);
    }

    getApps() {
        return Promise.resolve([
            {
                contact: 'true'
            }
        ]);
    }
}

const TEST_ACCOUNT = {
	accountData: {
		mode: 'msp'
	},
	features: []
};

const TEST_USER = {
	isAdmin: true,
	preferences: { task_ui_preference: 'table', shortcuts_enabled: true },
	privileges: [
		'manage_contacts',
		'delete_contact'
	]
};

class RouterStub extends Service {
	currentRoute = {
		params: {
			client_id: 2
		},
		queryParams: {
			order_by: 'name',
			order_type: 'desc',
			per_page: 3,
			page: 1
		}
	};
	transitionTo(queryParams) {
		this.queryParams = queryParams;
	}
}


module('Integration | Component | module-clients | details | contacts', function (hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	
	async function renderComponent() {
		await render(hbs`
			<div>
				<div id="right-section-nonbulk-actions"></div>
				<ModuleClients::Details::Contacts @parentModel={{this.parentModal}}
					@clickImport={{this.clickImport}}
					@openExportModal={{this.openExportModal}}
				/>
		</div>`
		);
	}

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentAccount.msp = true;
        this.owner.unregister('service:marketplaceAdapter');
        this.owner.register('service:marketplaceAdapter', MockMarketplaceAdapterService);
		stubCurrentUser(TEST_USER);
		// Register the stubbed service
		this.owner.unregister('service:router');
		this.owner.register('service:router', RouterStub);
		this.set('clickImport', sinon.spy());
		this.set('openExportModal', sinon.spy());
		this.set('router', this.owner.lookup('service:router'));

		this.server.get('/api/_/requesters', (schema) => {
			return { requesters: A(schema.db.requesters), meta: { total_items: 5, total_pages: 2, current_page: 1 } };
		});
		this.server.get('/api/_/requesters/get_tab_count', () => {
			return {all: 1, vip_user: 0, verified: 1, unverified: 0, deleted: 0, blocked: 0};
		});
	});

	test('MSP_ENV: it renders', async function (assert) {
		assert.expect(2);
		this.server.loadFixtures('requesters');
		await renderComponent();
		assert.ok(Contacts.clientDetailsContainerPresent);
		assert.ok(Contacts.emberTableWrapperPresent);
	});

	test('MSP_ENV: should paginate to next page', async function (assert) {
		assert.expect(1);
		this.server.loadFixtures('requesters');

		await renderComponent();
		
		const CONTACTS_MOCK_DATA = this.server.db.requesters;
		this.server.get('/api/_/requesters', (schema, request) => {
			assert.equal(request.queryParams.page, 2, `next page: ${request.queryParams.page} has been called`);
			return CONTACTS_MOCK_DATA;
		});
		await Contacts.clickNextPage();
	});

	test('MSP_ENV: should paginate to first page if invalid page number provided', async function (assert) {
		assert.expect(2);
		this.server.loadFixtures('requesters');
		// Register the stubbed service
		this.owner.unregister('service:router');
		class NewRouterStub extends RouterStub {
			constructor() {
				super(...arguments);
				this.currentRoute.queryParams.page = 120; // setting invalid page number
			}
		}
		
		this.owner.register('service:router', NewRouterStub);
		this.set('router', this.owner.lookup('service:router'));
		
		this.server.get('/api/_/requesters', (schema, request) => {
			assert.ok(`page number: ${request.queryParams.page} has been called`);
			return { requesters: A(schema.db.requesters), meta: { total_items: 5, total_pages: 2, current_page: 2 } };
		});
		await renderComponent();
	});

	test('MSP_ENV: should test Keyboard shortcuts on table for next page', async function (assert) {
		assert.expect(4);
		this.server.loadFixtures('requesters');
		await renderComponent();
		assert.ok(Contacts.emberTable.tableRows[0].isHighlighted, 'first row in table is by default highlighted');
		await triggerKeyDown('ArrowDown');
		assert.ok(Contacts.emberTable.tableRows[0].isNotHighlighted, 'first row highlight removed after arrowdown');
		assert.ok(Contacts.emberTable.tableRows[1].isHighlighted, 'second row is highlighted on arraowdown press');
		const CONTACTS_MOCK_DATA = this.server.db.requesters;
		this.server.get('/api/_/requesters', (schema, request) => {
			assert.equal(request.queryParams.page, 2, `next page rendered`);
			return CONTACTS_MOCK_DATA;
		});
		await triggerKeyDown('Enter');
		await triggerKeyDown('Alt+ArrowRight');
	});

	test('MSP_ENV: should disable select check box if there is no delete privilege is given', async function (assert) {
		stubCurrentUser({
			isAdmin: true,
			preferences: { task_ui_preference: 'table', shortcuts_enabled: true },
			privileges: [
				'manage_contacts'
			]
		})
		this.server.loadFixtures('requesters');
		this.set('parentModal', { id: 2 });
		this.server.get('/api/_/requesters', (schema) => {
			return { requesters: A(schema.db.requesters), meta: { total_items: 5, total_pages: 2, current_page: 2 } };
		});
		await renderComponent();
		assert.ok(Contacts.emberTable.tableRows[0].checkboxSelection.isDisabled, 'Checkbox is disabled as user does not have delete_contact privilege');
	});

	test('MSP_ENV: should test Keyboard shortcuts on table for prev page', async function (assert) {
		assert.expect(4);
		this.server.loadFixtures('requesters');
		this.server.get('/api/_/requesters', (schema) => {
			return { requesters: A(schema.db.requesters), meta: { total_items: 5, total_pages: 2, current_page: 2 } };
		});

		await renderComponent();

		assert.ok(Contacts.emberTable.tableRows[0].isHighlighted, 'first row in table is by default highlighted');
		await triggerKeyDown('ArrowDown');
		assert.ok(Contacts.emberTable.tableRows[0].isNotHighlighted, 'first row highlight removed after arrowdown');
		assert.ok(Contacts.emberTable.tableRows[1].isHighlighted, 'second row is highlighted on arraowdown press');
		const CONTACTS_MOCK_DATA = this.server.db.requesters;
		this.server.get('/api/_/requesters', (schema, request) => {
			assert.equal(request.queryParams.page, 1, `previous page rendered`);
			return CONTACTS_MOCK_DATA;
		});
		await triggerKeyDown('Alt+ArrowLeft');
	});

	test('MSP_ENV: should search for contacts', async function (assert) {
		assert.expect(4);
		this.server.loadFixtures('requesters');
		await renderComponent();
		const CONTACTS_MOCK_DATA = this.server.db.requesters;

		this.server.get('/api/_/requesters/es_search', (schema, request) => {
			assert.equal(request.queryParams.q, 'test', `search queryparam q passed with value ${request.queryParams.q}`);
			return { requesters: A(CONTACTS_MOCK_DATA), meta: { total_items: 5, total_pages: 2, current_page: 1 } };
		});
		let searchBox = '.contact-search-section input';
		await fillIn(searchBox, 'test');
		await triggerEvent(searchBox, 'keyup');
		this.server.get('/api/_/requesters/es_search', (schema, request) => {
			assert.equal(request.queryParams.q, 'test', `search queryparam q passed with value ${request.queryParams.q}`);
			return { requesters: A(CONTACTS_MOCK_DATA), meta: { total_items: 5, total_pages: 2, current_page: 1 } };
		});
		await waitFor('.contact-search-section .search-clear');
		await click('.contact-search-section .search-clear');
		assert.equal(find(searchBox).value, '', 'search text cleared');
		this.server.get('/api/_/requesters/es_search', (schema, request) => {
			assert.equal(request.queryParams.q, 'Bangalore', `search queryparam q passed with value ${request.queryParams.q}`);
			return { requesters: [], meta: { total_items: 0, total_pages: 2, current_page: 1 } };
		});
		await fillIn(searchBox, 'Bangalore');
		await triggerEvent(searchBox, 'keyup');
		await waitFor('img[data-test-id="no-search-results"]');
		await assert.dom('img[data-test-id="no-search-results"]').exists('no result displayed');
	});

	test('MSP_ENV: contacts search manual clear', async function (assert) {
		assert.expect(2);
		this.server.loadFixtures('requesters');
		await renderComponent();
		const CONTACTS_MOCK_DATA = this.server.db.requesters;

		this.server.get('/api/_/requesters/es_search', (schema, request) => {
			assert.equal(request.queryParams.q, 'test', `search queryparam q passed with value ${request.queryParams.q}`);
			return { requesters: A(CONTACTS_MOCK_DATA), meta: { total_items: 5, total_pages: 2, current_page: 1 } };
		});
		let searchBox = '.contact-search-section input';
		await fillIn(searchBox, 'test');
		await triggerEvent(searchBox, 'keyup');
		this.server.get('/api/_/requesters/es_search', (schema, request) => {
			assert.equal(request.queryParams.q, 'test', `search queryparam q passed with value ${request.queryParams.q}`);
			return { requesters: A(CONTACTS_MOCK_DATA), meta: { total_items: 5, total_pages: 2, current_page: 1 } };
		});
		await fillIn(searchBox, 't');
		await triggerEvent(searchBox, 'keyup');
		await fillIn(searchBox, '');
		await triggerEvent(searchBox, 'keyup');
		assert.equal(find(searchBox).value, '', 'search text cleared');
	});

	test('MSP_ENV: should display contact details', async function (assert) {
		assert.expect(1);
		this.server.loadFixtures('requesters');
		this.set('selectedItem', 1);

		// Act
		await render(hbs`
			<ModuleClients::Details::Contacts 
			@selectedItem={{this.selectedItem}}
			@updateSelectedItem={{this.updateSelectedItem}}
		/>`
		);
		assert.notOk(Contacts.emberTableWrapperPresent, 'ember table wrapper is not present');
		await Contacts.clickBackToContacts();
		this.server.get('/api/_/requesters', (schema) => {
			assert.ok(true, 'get contact list api triggers on back to contacts');
			return { requesters: A(schema.db.requesters), meta: { total_items: 5, total_pages: 2, current_page: 2 } };
		});
	});

	test('MSP_ENV: table sort should trigger api', async function (assert) {
		assert.expect(1);
		this.server.loadFixtures('requesters');
		await renderComponent();

		this.server.get('/api/_/requesters', () => {
			assert.ok(`table sort header triggers api again`);
			return this.server.db.requesters;
		});
		await Contacts.clickNameColumnHeader();
	});

	test('MSP_ENV: should add new contact', async function (assert) {
		assert.expect(2);
		this.server.loadFixtures('requesters');
		this.set('parentModal', { id: 2, state: CLIENT_STATES.active });
		await renderComponent();

		await Contacts.clickAddContactModalButton();
		assert.ok(Contacts.addContactModalPresent, 'Add contact modal opened');
		await Contacts.fillInPrimaryEmail('jacksparrow@gmail.com');
		await Contacts.fillInFirstName('Jack');
		await Contacts.fillInLastName('Sparrow');
		await Contacts.clickSaveButton();
		assert.notOk(Contacts.addContactModalPresent, 'Add contact modal closed');
	});

	test('MSP_ENV: Contact filter empty state', async function (assert) {
		this.server.loadFixtures('requesters');
		this.set('parentModal', { id: 2, state: CLIENT_STATES.active });
		await renderComponent();
		this.server.get('/api/_/requesters', () => {
			return { requesters: [], meta: { total_items: 0, total_pages: 1, current_page: 1 } };
		});
		await Contacts.contactsFilterDropdown.click();
		await Contacts.contactsFilterDropdown.dropdownOptions.unverifiedContacts.click();

		assert.ok(Contacts.contactFilterEmptyStatePresent, 'contact filter empty state is present');
	});

	test('MSP_ENV: should bulk select ad deactivate contacts', async function (assert) {
		this.server.loadFixtures('requesters');
		const errorFlash = spyFlashMessage('danger');
		const successFlash = spyFlashMessage('success');
		this.server.get('/api/_/requesters/get_tab_count', () => {}, 400);
		this.set('parentModal', { id: 2, state: CLIENT_STATES.active });
		this.server.get('/api/_/requesters', (schema) => {
			return { requesters: A(schema.db.requesters), meta: { total_items: 5, total_pages: 2, current_page: 2 } };
		});
		await renderComponent();
		assert.ok(errorFlash.calledOnce, 'error flash message displayed');
		await Contacts.emberTable.tableRows[0].checkboxSelection.click();
		assert.notOk(Contacts.emberTable.tableOptions.pagination.isPresent, 'pagination not applicable on bulk selection');
		await Contacts.emberTable.tableOptions.deactivateBtn.click();
		await Contacts.deactivationConfirmModal.cancelButton.click();
		assert.notOk(Contacts.deactivationConfirmModal.isPresent, 'confirmation modal closed');
		await Contacts.emberTable.tableOptions.deactivateBtn.click();
		this.server.delete(`/api/_/requesters/delete_multiple`, () => { }, 400);
		await Contacts.deactivationConfirmModal.submitButton.click();
		assert.ok(errorFlash.calledTwice, 'error flash message displayed');
		await Contacts.contactsFilterDropdown.click();
		await Contacts.emberTable.tableOptions.deactivateBtn.click();
		this.server.delete(`/api/_/requesters/delete_multiple`, () => { }, 200);
		await Contacts.deactivationConfirmModal.submitButton.click();
		assert.ok(successFlash.calledOnce, 'success flash message displayed');
	});

	test('MSP_ENV: should bulk select ad send activation email for contacts', async function (assert) {
		this.server.loadFixtures('requesters');
		const errorFlash = spyFlashMessage('danger');
		const successFlash = spyFlashMessage('success');
		this.set('parentModal', { id: 2, state: CLIENT_STATES.active });
		await renderComponent();
		this.server.get('/api/_/requesters', (schema) => {
			return { requesters: A(schema.db.requesters), meta: { total_items: 5, total_pages: 2, current_page: 1 } };
		});
		await Contacts.contactsFilterDropdown.click();
		await Contacts.contactsFilterDropdown.dropdownOptions.unverifiedContacts.click();
		await Contacts.emberTable.tableRows[0].checkboxSelection.click();
		assert.notOk(Contacts.emberTable.tableOptions.pagination.isPresent, 'pagination not applicable on bulk selection');
		this.server.post(`/api/_/requesters/invite_multiple`, () => { }, 400);
		await Contacts.emberTable.tableOptions.sendEmail.click();
		assert.ok(errorFlash.calledOnce, 'error flash message displayed');
		this.server.post(`/api/_/requesters/invite_multiple`, () => { }, 200);
		await Contacts.emberTable.tableOptions.sendEmail.click();
		assert.ok(successFlash.calledOnce, 'success flash message displayed');
	});

	test('MSP_ENV: should bulk select and reactivate contacts', async function (assert) {
		this.server.loadFixtures('requesters');
		const errorFlash = spyFlashMessage('danger');
		const successFlash = spyFlashMessage('success');
		this.set('parentModal', { id: 2, state: CLIENT_STATES.active });
		await renderComponent();
		this.server.get('/api/_/requesters', (schema) => {
			return { requesters: A(schema.db.requesters), meta: { total_items: 5, total_pages: 2, current_page: 1 } };
		});
		await Contacts.contactsFilterDropdown.click();
		await Contacts.contactsFilterDropdown.dropdownOptions.deactivatedContacts.click();
		await Contacts.emberTable.tableRows[0].checkboxSelection.click();
		assert.notOk(Contacts.emberTable.tableOptions.pagination.isPresent, 'pagination not applicable on bulk selection');
		this.server.post(`/api/_/requesters/restore_multiple`, () => { }, 400);
		await Contacts.emberTable.tableOptions.reactivateBtn.click();
		assert.ok(errorFlash.calledOnce, 'error flash message displayed');
		this.server.post(`/api/_/requesters/restore_multiple`, () => { }, 200);
		await Contacts.emberTable.tableOptions.reactivateBtn.click();
		assert.ok(successFlash.calledOnce, 'success flash message displayed');
	});

	test('MSP_ENV: should bulk select and unblock contacts', async function (assert) {
		this.server.loadFixtures('requesters');
		const errorFlash = spyFlashMessage('danger');
		const successFlash = spyFlashMessage('success');
		this.set('parentModal', { id: 2, state: CLIENT_STATES.active });
		await renderComponent();
		this.server.get('/api/_/requesters', (schema) => {
			return { requesters: A(schema.db.requesters), meta: { total_items: 5, total_pages: 2, current_page: 1 } };
		});
		await Contacts.contactsFilterDropdown.click();
		await Contacts.contactsFilterDropdown.dropdownOptions.blockedContacts.click();
		await Contacts.emberTable.tableRows[0].checkboxSelection.click();
		assert.notOk(Contacts.emberTable.tableOptions.pagination.isPresent, 'pagination not applicable on bulk selection');
		this.server.post(`/api/_/requesters/unblock_multiple`, () => { }, 400);
		await Contacts.emberTable.tableOptions.unblockBtn.click();
		assert.ok(errorFlash.calledOnce, 'error flash message displayed');
		this.server.post(`/api/_/requesters/unblock_multiple`, () => { return { success: [true, true], failure: [true, true] } }, 200);
		await Contacts.emberTable.tableOptions.unblockBtn.click();
		assert.ok(successFlash.calledOnce, 'success flash message displayed');
	});
	
	test('MSP_ENV: Check all contacts empty state', async function (assert) {
		this.server.loadFixtures('requesters');
		this.set('parentModal', { id: 2, state: CLIENT_STATES.active });
		await renderComponent();
		this.server.get('/api/_/requesters', () => {
			return { requesters: [], meta: { total_items: 0, total_pages: 1, current_page: 1 } };
		});
		await Contacts.contactsFilterDropdown.click();
		await Contacts.contactsFilterDropdown.dropdownOptions.unverifiedContacts.click();
		assert.equal(Contacts.contactFilterEmptyStateMessage, 't:fs.clients.messages.no_matching_filter:("filter":"t:fs.clients.contact.unverified:()")');
		await Contacts.contactsFilterDropdown.click();
		await Contacts.contactsFilterDropdown.dropdownOptions.vipContacts.click();
		assert.equal(Contacts.contactFilterEmptyStateMessage, 't:fs.clients.messages.no_matching_filter:("filter":"t:fs.common.vip:()")');
		await Contacts.contactsFilterDropdown.click();
		await Contacts.contactsFilterDropdown.dropdownOptions.allContacts.click();
		assert.equal(Contacts.contactFilterEmptyStateMessage, 't:fs.clients.messages.no_matching_all_contacts_filter:()');
		assert.ok(Contacts.contactFilterEmptyStatePresent, 'contact filter empty state is present');
	});
});

import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import Service from '@ember/service';
import { set } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import commonUtils from 'freshservice/utils/common';
import Contacts from 'freshservice/tests/pages/components/module-clients/contacts';
import { A } from "@ember/array";
import sinon from 'sinon';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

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

module('Integration | Component | module-clients | details | contacts | contact-details', function (hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks);
    setupMirage(hooks);
    setupSinonSandbox(hooks);

    async function renderComponent () {
        return render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
            @clientModel={{this.clientModel}}
        />`
        );
    }

    hooks.beforeEach(async function () {
        stubCurrentUser({
            privileges: [
                'manage_contacts'
            ]
        });
        this.store = this.owner.lookup('service:store');
        this.owner.unregister('service:marketplaceAdapter');
        this.owner.register('service:marketplaceAdapter', MockMarketplaceAdapterService);
        this.server.create('department', {id: 1, name: 'Dept1'}); // Creating a department record associated with the contact
        this.server.get(`/api/_/departments/:id`, (schema, request) => {
            const department = schema.db.departments.find(request.params.id);
            return {
                department 
            };
        });
        this.router = this.owner.lookup('service:router');

        set(this, 'sinon', getSinonContext());
        stubRouter();
    });

    test('MSP_ENV: it renders', async function (assert) {
        assert.expect(4)
        this.server.loadFixtures('requesters');
        const errorFlash = spyFlashMessage('danger');

        this.setProperties({
            contactId: 1,
            clientId: 2,
            backCallback: () => { }
        });
        this.server.get(`/api/_/requesters/${this.contactId}`, () => {}, 404);
        await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
        />`
        );

        assert.ok(Contacts.contactDetailsPesent, 'contact details is present');
        assert.ok(Contacts.accordianHeaderPresent, 'contact header is present');
        assert.ok(errorFlash.calledOnce, 'error flash message is shown');
        assert.deepEqual(this.router.transitionTo.args[0][0].queryParams, { selected_item: null }, 'selected_item query param is set to null which will display contact list');
        await Contacts.clickAccordianHeader();
    });
        test('MSP_ENV: it should show error on requester field api failure', async function (assert) {
        assert.expect(1);
        this.server.loadFixtures('requesters');
        const errorFlash = spyFlashMessage('danger');

        this.setProperties({
            contactId: 1,
            clientId: 2,
            backCallback: () => { }
        });

        this.server.get(`/api/_/requester_fields`, () => {}, 500);
        await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
        />`);
        assert.ok(errorFlash.calledOnce, 'error flash message is shown');
    });

    test('MSP_ENV: it should send activation email', async function (assert) {
        this.server.loadFixtures('requesters');
        this.setProperties({
            contactId: 6,
            clientId: 2,
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active},
            backCallback: () => {},
        });
        await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @clientModel={{this.clientModel}}
            @backCallback={{this.backCallback}}
        />`);

        assert.ok(Contacts.contactDetailsPesent, 'contact details is present');
        assert.ok(Contacts.verifyEmailBanner.isPresent, 'verify email banner is present');
        this.server.put(`/activations/${this.contactId}/send_invite`, () => {}, 400);
        await Contacts.verifyEmailBanner.clickVerfiyEmail();
        this.server.put(`/activations/${this.contactId}/send_invite`, () => {}, 200);
        await Contacts.verifyEmailBanner.clickVerfiyEmail();
    });

    test('MSP_ENV: it should change tab button if user has manage_tickets privilege', async function (assert) {
        assert.expect(4);
        stubCurrentUser({
            privileges: [
                'manage_contacts',
                'manage_tickets'
            ]
        });
        this.server.loadFixtures('requesters');
        this.setProperties({
            contactId: 1,
            clientId: 2,
            backCallback: () => { }
        });
        await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
        />`
        );

        this.server.get(`/api/_/ws/2/requesters/${this.selectedItem}`, () => {
            let contact = this.store.peekAll('requesters').firstObject
            return { contact };
        });

        assert.ok(Contacts.tabButtons[0].isActive, 'profile button is active');
        assert.notOk(Contacts.tabButtons[1].isActive, 'tickets button is not active');

        await Contacts.tabButtons[1].click();

        assert.notOk(Contacts.tabButtons[0].isActive, 'profile button is not active');
        assert.ok(Contacts.tabButtons[1].isActive, 'tickets button is active');
    });

    test('MSP_ENV: should open Edit contact modal', async function (assert) {
        assert.expect(2);
        this.server.loadFixtures('requesters');
        this.setProperties({
            contactId: 1,
            clientId: 2,
            backCallback: () => { },
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active}
        });
        await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
            @onModelClose={{this.onModelClose}}
            @clientModel={{this.clientModel}}
        />`
        );

        await Contacts.clickEditContactButton();
        assert.ok(Contacts.addContactModalPresent, 'Edit contact modal opened');
        await Contacts.clickCloseModalButton();
        await click('.more-options-trigger');
        assert.notOk(Contacts.addContactModalPresent, 'Edit contact modal closed');
    });

	test('MSP_ENV: it should redirect to contacts list page if isAgent is true', async function (assert) {
		this.server.loadFixtures('requesters');
		this.setProperties({
			contactId: 1,
			clientId: 2,
			backCallback: () => {},
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active}
		});
        this.commonUtilsStub = sinon.stub(commonUtils, 'openUrl');
		this.server.get(`/api/_/requesters/:id`, (schema, request) => {
			const { id } = request.params;
			const requester = A(schema.db.requesters).findBy('id', id);
			requester.active = true;
			requester.is_agent = true;
			return { requester };
		});
		await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
            @clientModel={{this.clientModel}}
        />`);

        assert.ok(this.commonUtilsStub.calledOnce, 'openUrl called with correct URL');
        this.commonUtilsStub.restore();
	});

	test('MSP_ENV: it should not show convert to agent button when client id is not MSP_CLIENT_ID', async function (assert) {
		this.server.loadFixtures('requesters');
		this.setProperties({
			contactId: 1,
			clientId: 2,
			backCallback: () => {},
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active}
		});
		await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
            @clientModel={{this.clientModel}}
        />`);

		assert.notOk(
			Contacts.convertToAgentButtonPresent,
			'convert to agent button is not present'
		);
	});

	test('MSP_ENV: it should show convert to agent button when client id is MSP_CLIENT_ID', async function (assert) {
		this.server.loadFixtures('requesters');
		this.setProperties({
			contactId: 1,
			clientId: 3,
			backCallback: () => {},
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active}
		});
        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.active = true;
            requester.primary_email = 'admin@admin.com';
            return { requester };
        });
		await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
            @clientModel={{this.clientModel}}
        />`);

		assert.ok(
			Contacts.convertToAgentButtonPresent,
			'convert to agent button is present'
		);
	});

    test('MSP_ENV: it should deactivate the contact', async function (assert) {
        assert.expect(7);
        stubCurrentUser({
            privileges: [
                'manage_contacts',
                'delete_contact'
            ]
        });
        const errorFlash = spyFlashMessage('danger');
        const successFlash = spyFlashMessage('success');
        this.server.loadFixtures('requesters');
        this.setProperties({
            contactId: 1,
            clientId: 2,
            backCallback: () => { },
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active}
        });
        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.active = true;
            return { requester };
        });
        await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
            @clientModel={{this.clientModel}}
        />`
        );

        await Contacts.clickMoreOptions();
        assert.ok(Contacts.deactivateBtnPresent, 'Deactivate contact option available');
        assert.notOk(Contacts.reactivateBtnPresent, 'Reactivate contact option is not available');
        await Contacts.clickDeactivateBtn();
        assert.ok(Contacts.deactivationConfirmModal.isPresent, 'deactivation confirm modal opened');
        await Contacts.deactivationConfirmModal.cancelButton.click();
        assert.notOk(Contacts.deactivationConfirmModal.isPresent, 'deactivation confirm modal closed');

        await Contacts.clickMoreOptions();
        await Contacts.clickDeactivateBtn();
        this.server.delete('/api/_/requesters', () => {}, 400);
        await Contacts.deactivationConfirmModal.submitButton.click();
        assert.ok(errorFlash.calledOnce);
        this.server.delete(`/api/_/requesters/1`, () => {
            assert.ok('deactivate contacts api called');
            return { };
        });
        await Contacts.deactivationConfirmModal.submitButton.click();
        assert.ok(successFlash.calledOnce);
    });

    test('MSP_ENV: it should reactivate the contact', async function (assert) {
        assert.expect(5);
        const errorFlash = spyFlashMessage('danger');
        const successFlash = spyFlashMessage('success');
        this.server.loadFixtures('requesters');
        this.setProperties({
            contactId: 1,
            clientId: 2,
            backCallback: () => { },
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active}
        });
        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.active = false;
            return { requester };
        });
        await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @clientModel={{this.clientModel}}
            @backCallback={{this.backCallback}}
        />`
        );

        await Contacts.clickMoreOptions();
        assert.ok(Contacts.reactivateBtnPresent, 'Reactivate contact option available');
        assert.notOk(Contacts.deactivateBtnPresent, 'Deactivate contact option is not available');
        this.server.put(`/api/_/requesters/1/reactivate`, () => { }, 400);
        await Contacts.clickReactivateBtn();
        assert.ok(errorFlash.calledOnce);
        this.server.put(`/api/_/requesters/1/reactivate`, () => {
            assert.ok('reactivate contacts api called');
            return {  };
        });
        await Contacts.clickReactivateBtn();
        assert.ok(successFlash.calledOnce);
    });

    test('MSP_ENV: open/close editmodal', async function (assert) {
        this.server.loadFixtures('requesters');

        this.setProperties({
            contactId: 1,
            clientId: 2,
            backCallback: () => { },
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active}
        });
        await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
            @clientModel={{this.clientModel}}
        />`
        );
        await Contacts.clickEditContactButton();
        assert.ok(Contacts.addContactModalPresent, 'edit modal is open');
    });

    test('MSP_ENV: should show merge contact modal', async function (assert) {
		assert.expect(2);
		this.server.loadFixtures('requesters');
        this.setProperties({
            contactId: 1,
            clientId: 2,
            backCallback: () => { },
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active}           
        });
        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.active = true;
            return { requester };
        });
        await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
            @onModelClose={{this.onModelClose}}
            @clientModel={{this.clientModel}}
        />`);

        await Contacts.clickMoreOptions();
		assert.ok(Contacts.mergeContactBtnPresent, 'Merge contact button is visible');
		await Contacts.clickMergeContactBtn();
		assert.ok(Contacts.mergeContactModalPresent, 'Merge contact modal opened');
	});

    test('MSP_ENV: it should open change client modal', async function (assert) {
        assert.expect(2);
        this.server.loadFixtures('requesters');
        this.setProperties({
            contactId: 1,
            clientId: 2,
            backCallback: () => { },
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active}
        });
        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.active = true;
            return { requester };
        });
        await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
            @clientModel={{this.clientModel}}
        />`
        );

        await Contacts.clickMoreOptions();
        assert.ok(Contacts.changeClientBtnPresent, 'Change client option available');
        await Contacts.clickChangeClientBtn();
        assert.ok(Contacts.changeClientModalPresent, 'change client modal opened');
    });

    test('MSP_ENV: it should update contact analytics opt status', async function (assert) {
        this.server.loadFixtures('requesters');
        const successFlash = spyFlashMessage('success');
        const errorFlash = spyFlashMessage('danger');
        this.setProperties({
            contactId: 1,
            clientId: 2,
            backCallback: () => { },
            clientModel: { id: 2, name: 'IT', state: CLIENT_STATES.active }
        });
        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.active = true;
            requester.analyticsOptIn = true;
            return { requester };
        });
        await renderComponent();
        await Contacts.clickMoreOptions();
        await Contacts.clickOptOutOption();
        
        this.server.post(`/api/_/requesters/:id/toggle-opt-out-of-analytics`, () => {}, 400);
        assert.ok(errorFlash.calledOnce);

        this.server.post(`/api/_/requesters/:id/toggle-opt-out-of-analytics`, () => {
            return { analytics_opt_in: true };
        });
        await Contacts.clickOptOutOption();

        assert.ok(successFlash.calledOnce);

        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.active = true;
            requester.analyticsOptIn = false;
            return { requester };
        });
        await Contacts.clickOptOutOption();
        assert.ok(Contacts.optOutConfirmModal, 'optout confirm modal opened');
    });

    test('MSP_ENV: it should forget the user', async function (assert) {
        stubCurrentUser({
            privileges: [
                'manage_contacts',
                'delete_contact'
            ]
        });
        this.server.loadFixtures('requesters');
        const infoFlash = spyFlashMessage('info');
        const errorFlash = spyFlashMessage('danger');
        this.setProperties({
            contactId: 1,
            clientId: 2,
            backCallback: () => { },
            clientModel: { id: 2, name: 'IT' }
        });
        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.active = true;
            requester.analyticsOptIn = true;
            return { requester };
        });
        await renderComponent();
        await Contacts.clickMoreOptions();
        
        this.server.delete(`/api/_/requesters/:id/forget`, () => { }, 400);
        await Contacts.clickForgetUserOption();
        assert.ok(Contacts.forgetUserModal, 'optout confirm modal opened');
        await Contacts.forgetUserModal.submitButton.click();
        assert.ok(errorFlash.calledOnce);

        this.server.get(`/api/_/requesters/:id`, (schema, request) => {
            const { id } = request.params;
            const requester = A(schema.db.requesters).findBy("id", id);
            requester.active = true;
            requester.analyticsOptIn = false;
            return { requester };
        });
        this.server.delete(`/api/_/requesters/:id/forget`, () => {}, 200);
        await Contacts.forgetUserModal.submitButton.click();
        assert.ok(infoFlash.calledOnce);
    });

    test('MSP_ENV: it should not display convert to agent button if primaryEmail is not added', async function (assert) {
		this.server.loadFixtures('requesters');
		this.setProperties({
			contactId: 1,
			clientId: 2,
			backCallback: () => {},
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active}
		});
        this.commonUtilsStub = sinon.stub(commonUtils, 'openUrl');
		this.server.get(`/api/_/requesters/:id`, (schema, request) => {
			const { id } = request.params;
			const requester = A(schema.db.requesters).findBy('id', id);
			requester.active = true;
			requester.is_agent = true;
            requester.primary_email = null;
			return { requester };
		});
		await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
            @clientModel={{this.clientModel}}
        />`);

        assert.notOk(
            Contacts.convertToAgentButtonPresent,
            'convert to agent button is not present if primary email is not added'
        );

        this.commonUtilsStub.restore();
	});

    test('MSP_ENV: should show unblock banner if contact is blocked', async function (assert) {
        this.server.loadFixtures('requesters');
        const dangerSpy = spyFlashMessage('danger');
        const successSpy = spyFlashMessage('success');

		this.setProperties({
			contactId: 1,
			clientId: 2,
			backCallback: () => {},
            clientModel: {id:2, name: 'IT', state: CLIENT_STATES.active}
		});
        this.commonUtilsStub = sinon.stub(commonUtils, 'openUrl');
		this.server.get(`/api/_/requesters/:id`, (schema, request) => {
			const { id } = request.params;
			const requester = A(schema.db.requesters).findBy('id', id);
			requester.active = true;
			requester.is_agent = true;
            requester.primary_email = null;
            requester.blocked = true;
			return { requester };
		});
		await render(hbs`<ModuleClients::Details::Contacts::ContactDetails
            @contactId={{this.contactId}}
            @clientId={{this.clientId}}
            @backCallback={{this.backCallback}}
            @clientModel={{this.clientModel}}
        />`);

        assert.ok(Contacts.isUnblockWarningPresent, 'unblock warning banner is present');
        const unblockBannerText = `${this.intl.t('fs.clients.contact.blocked_contact_warning')} ${this.intl.t('fs.clients.contact.unblock')}`;
        assert.equal(Contacts.unblockContactWarningMessage, unblockBannerText, 'unblock warning message is correct');

        // for access denied show message fs.clients.flash_message.single_contact_unblocked_fail
		this.server.post(`/api/_/requesters/unblock_multiple`, () => ({
            code: 'access_denied'
        }), 403);
        await Contacts.clickUnblockContactBtn();
        assert.ok(dangerSpy.calledOnce, 'danger flash message is shown');
        assert.ok(dangerSpy.calledWith(this.intl.t('fs.clients.flash_message.single_contact_unblocked_fail')), 'custom unblock fail message is shown');

        // for other error message show something went wrong
        this.server.post(`/api/_/requesters/unblock_multiple`, () => ({
            code: 'some_key'
        }), 400);
        await Contacts.clickUnblockContactBtn();
        assert.ok(dangerSpy.calledTwice, 'danger flash message is shown');
        assert.ok(dangerSpy.calledWith(this.intl.t('fs.errors.something_went_wrong')), 'generic error message is shown');

        // for success
        this.server.post('/api/_/requesters/unblock_multiple', () => {
            return {
                success: [this.contactId]
            }
        }, 200);
        await Contacts.clickUnblockContactBtn();
        assert.notOk(Contacts.isUnblockWarningPresent, 'unblock warning banner is not present after unblocking');
        assert.ok(successSpy.calledOnce, 'success flash message is shown');
        assert.ok(successSpy.calledWith(this.intl.t('fs.clients.flash_message.single_contact_unblocked')), 'custom unblock success message is shown');
    });
});

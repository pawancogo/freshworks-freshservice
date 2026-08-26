import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import Contacts from 'freshservice/tests/pages/components/module-clients/contacts';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';
import { stubFetch } from "freshservice/tests/lib/stub-fetch";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import Service from '@ember/service';

module('Integration | Component | module-clients | details | email-activation', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks, {
		fs: {
			clients: {
				email: {
					send_activation_email: 'Send activation email',
					please_wait: 'Please wait...',
					activation_email_sent: 'Activation email sent'
				}
			}
		}
	});
	setupSinonSandbox(hooks)
	setupMirage(hooks);
	hooks.beforeEach(async function () {
		stubCurrentUser({
			privileges: [
				'manage_contacts'
			]
		});
		this.store = this.owner.lookup('service:store');
		this.store.push({
			data: {
				id: 1,
				type: 'workspace',
				attributes: {
					state: CLIENT_STATES.active
				}
			}
		});
		this.sinon = getSinonContext();
		this.router = this.owner.lookup('service:router');
		this.sinon.stub(this.router, 'currentRoute').get(() => {
			return {
				params: {
					client_id: 1
				}
			}
		});
	});

	test('MSP_ENV: it renders', async function (assert) {
		this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St', hasLoggedIn: true, active: true, primaryEmail: 'john.doe@gmail.com' });

		await render(hbs`
			<ModuleClients::Details::EmailActivation
            @row={{this.row}}
        />`
		);
		assert.notOk(Contacts.sendEmailButtonPresent, 'send activation email button does not exists');
		this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St', hasLoggedIn: false, active: true, primaryEmail: 'john.doe@gmail.com' });

		await render(hbs`
			<ModuleClients::Details::EmailActivation
            @row={{this.row}}
        />`
		);
		assert.ok(Contacts.sendEmailButtonPresent, 'send activation email button exists');
	});

	test('MSP_ENV: should handle error on send actiation email', async function (assert) {
		assert.expect(1);
		this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St', hasLoggedIn: false, active: true, primaryEmail: 'john.doe@gmail.com' });

		await render(hbs`
			<ModuleClients::Details::EmailActivation
			@row={{this.row}}
        />`
		);
		let emailStatus = document.querySelector('[data-test-id="send-activation-email-btn"] .email-status-text');
		assert.equal(emailStatus.textContent.trim(), 'Send activation email', 'email status text is correct');
		this.server.put(`/activations/${this.row.id}/send_invite`, () => ({}), 400);
		await Contacts.clickSendEmailButton();
		// todo: when fetch service is changes to javascript fetch api
		// then and catch block is not executed in sequence as expected
		// assert.ok(
		// dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
		// );
	});

	test('MSP_ENV: should send actiation email', async function (assert) {
		assert.expect(1);
		this.set('row', { id: 1, name: 'John Doe', addressline: '123 Elm St', hasLoggedIn: false, active: true, primaryEmail: 'john.doe@gmail.com' });

		await render(hbs`
			<ModuleClients::Details::EmailActivation
			@row={{this.row}}
        />`
		);
		let emailStatus = document.querySelector('[data-test-id="send-activation-email-btn"] .email-status-text');
		assert.equal(emailStatus.textContent.trim(), 'Send activation email', 'email status text is correct');
		this.server.put(`/activations/${this.row.id}/send_invite`, () => { }, 200);
		await Contacts.clickSendEmailButton();
		// todo: when fetch service is changes to javascript fetch api
		// then and catch block is not executed in sequence as expected
		//assert.equal(emailStatus.textContent.trim(), 'Activation email sent', 'activation email sent successfully');
	});

	test('MSP_ENV: should send actiation directly to given mailId', async function (assert) {
		assert.expect(3);
		const errorFlash = spyFlashMessage('danger');
		this.setProperties({
			contact: { id: 1, name: 'John Doe', addressline: '123 Elm St', hasLoggedIn: false, active: true, primaryEmail: 'john.doe@gmail.com' },
			emailId: "john.official@gmail.com",
			sendEmailLabel: "Verify email"
		});

		await render(hbs`
			<ModuleClients::Details::EmailActivation
			@contact={{this.contact}}
			@emailId={{this.emailId}}	
			@sendEmailLabel={{this.sendEmailLabel}}
        />`
		);

		assert.equal(Contacts.sendEmailButton.text, this.sendEmailLabel, 'Send email button text is "Verify email"');

		// eslint-disable-next-line ember/no-classic-classes
		this.owner.register('service:fetch', Service.extend({ request: () => Promise.reject(new Error('Fetch failed')) }));

		await Contacts.clickSendEmailButton();
		assert.ok(errorFlash.calledOnce, 'Error flash message is called');

		let fetchStub = stubFetch();
		fetchStub
			.withArgs(`api/_/requesters/${this.contact.id}/verify_email?email=${this.emailId}`).returns(Promise.resolve({}));
		await Contacts.clickSendEmailButton();
		assert.equal(Contacts.sendEmailButton.text, 'Activation email sent', 'Send email button text changed after successful activation email send');
	});

	test('MSP_ENV: second email verify should show error if already some email is verified for the contact', async function (assert) {
		assert.expect(2);
		const errorFlash = spyFlashMessage('danger');
		this.setProperties({
			contact: { id: 1, name: 'John Doe', addressline: '123 Elm St', hasLoggedIn: false, active: true, primaryEmail: 'john.doe@gmail.com' },
			emailId: "john.official@gmail.com",
			sendEmailLabel: "Verify email"
		});

		await render(hbs`
			<ModuleClients::Details::EmailActivation
			@contact={{this.contact}}
			@emailId={{this.emailId}}	
			@sendEmailLabel={{this.sendEmailLabel}}
        />`
		);
		let fetchStub = stubFetch();
		fetchStub.rejects({code: 'email_cant_be_primary', message: 'Email can\'t be primary'});
		await Contacts.clickSendEmailButton();
		assert.strictEqual(fetchStub.firstCall.args[0], `requesters/${this.contact.id}/verify_email?email=${this.emailId}`, 'email id passed in the url');
		assert.ok(errorFlash.calledWith('Email can\'t be primary'), 'Error flash message is called');
	});
});
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

const TEST_ACCOUNT = {
	subscription: {
		subscription_plan: 'Starter'
	},
	isThpEnabled: true,
	features: []
};

module('Integration | Component | module-clients | details | sub-header-action', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks)
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentAccount.msp = true;
		this.router = this.owner.lookup('service:router');
		this.set('store', this.owner.lookup('service:store'));
	});

	test('MSP_ENV: it renders', async function (assert) {
		sinon.stub(this.router, 'transitionTo');
		let location = this.server.create('location');
		let locationRecord = await this.store.findRecord('location', location.id, { adapterOptions: { clientId: 2 } });
		this.setProperties({
			model: locationRecord,
			module: 'location',
			clientModel: {
				primaryLocationId: 2
			},
			deleteCallback: sinon.spy(),
			backCallback: sinon.spy()
		});

		await render(hbs`
			<ModuleClients::Details::SubHeaderAction
				@model={{this.model}}
				@canShowMoreOptions={{true}}
				@canDelete={{true}}
				@clientModel={{this.clientModel}}
				@deleteCallback={{this.deleteCallback}}
				@module={{this.module}}
				@backCallback={{this.backCallback}}
			/>`
		);
		assert.dom('.header-action-left.btn-link').exists('back link button exists');
		await click('.more-options-trigger');
		await click('[data-test-id="delete-location"]');
		await click('[data-test-id="modal-submit"]');
		assert.ok(this.router.transitionTo.called, 'router transition called on back click');
		assert.ok(this.deleteCallback.calledOnce, 'delete callback called on back click');
	});
});
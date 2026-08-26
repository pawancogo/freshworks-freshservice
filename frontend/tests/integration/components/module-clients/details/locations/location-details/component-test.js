import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import sinon from "sinon";
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

module('Integration | Component | module-clients | details | locations | location-details', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		const TEST_USER = {
			isAdmin: true,
			preferences: { task_ui_preference: 'table', shortcuts_enabled: true },
			privileges: [
				'manage_locations'
			]
		};
		stubCurrentUser(TEST_USER);
		this.store = this.owner.lookup('service:store');
		stubRouter();
		this.clientModel = { id: 2, name: 'IT' };
	});

	test('MSP_ENV: it renders', async function (assert) {
		assert.expect(4)
		this.server.loadFixtures('locations');
		this.setProperties({
			locationId: 1,
			backCallback: sinon.spy()
		})
		await render(hbs`
			<ModuleClients::Details::Locations::LocationDetails
				@sendActivationMail={{this.sendActivationConfig}}
				@locationId={{this.locationId}}
				@clientId={{2}}
				@backCallback={{this.backCallback}}
				@clientModel={{this.clientModel}}
			/>`
		);

		assert.dom('.location-details').exists('')
			.hasTagName('div');
		await click('.more-options-trigger');
		assert.dom('.primary-value').hasText('America');
		assert.dom('[data-test-id="mark-as-primary-location"]').exists('');
	});

	test('MSP_ENV: it should redirect to location list if record not found', async function (assert) {
		this.server.loadFixtures('locations');
		this.setProperties({
			locationId: 1,
			backCallback: sinon.spy()
		})
		const errorFlash = spyFlashMessage('danger');
		this.server.get(`/api/_/locations/${this.locationId}`, () => {}, 404);
		await render(hbs`
			<ModuleClients::Details::Locations::LocationDetails
				@sendActivationMail={{this.sendActivationConfig}}
				@locationId={{this.locationId}}
				@clientId={{2}}
				@backCallback={{this.backCallback}}
				@clientModel={{this.clientModel}}
			/>`
		);
		assert.ok(errorFlash.calledWithExactly(this.intl.t('fs.errors.generic_error')), 'Toast message is shown for record not found scenario');
		assert.deepEqual(this.router.transitionTo.args[0][0].queryParams, { selected_item: null }, 'selected_item query param is set to null which will display location list');
		this.server.get(`/api/_/locations/${this.locationId}`, () => {}, 500);
		await render(hbs`
			<ModuleClients::Details::Locations::LocationDetails
				@sendActivationMail={{this.sendActivationConfig}}
				@locationId={{this.locationId}}
				@clientId={{2}}
				@backCallback={{this.backCallback}}
				@clientModel={{this.clientModel}}
			/>`
		);
		assert.ok(errorFlash.calledWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'Toast message is shown for something went wrong scenario');
	});

	test('MSP_ENV: should show all the edit, delete, mark as primary options if manage_locations is enabled', async function (assert) {
		assert.expect(3);
		this.server.loadFixtures('locations');
		this.setProperties({
			locationId: 1,
			backCallback: sinon.spy()
		});
		await render(hbs`
			<ModuleClients::Details::Locations::LocationDetails
				@sendActivationMail={{this.sendActivationConfig}}
				@locationId={{this.locationId}}
				@clientId={{2}}
				@backCallback={{this.backCallback}}
				@clientModel={{this.clientModel}}
			/>`
		);

		this.server.get(`/api/_/ws/2/locations/${this.locationId}`, (schema, request) => {
			assert.equal(request.url, '/api/_/ws/2/locations/1', `get location details for location with ${this.locationId} called`);
			let location = this.store.peekAll('location').firstObject
			return { location };
		});

		await click('.more-options-trigger');
		assert.dom('[data-test-id="mark-as-primary-location"]').exists('');
		assert.dom('[data-test-id="delete-location"]').exists('');
		assert.dom('[data-test-id="edit-location"]').exists('');

	});
});
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import sinon from "sinon";
import Service from '@ember/service';
import { click, render, fillIn, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import FormUtils from 'freshservice/tests/pages/components/utils/form-fields';

const TEST_ACCOUNT = {
	accountData: {
		mode: 'msp'
	},
	features: []
};

class RouterStub extends Service {
	currentRoute = {
		params: {
			client_id: 2
		}
	};
	transitionTo(queryParams) {
		this.queryParams = queryParams;
	}
}

module('Integration | Component | module-clients | details | more-options', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		this.currentAccount = this.owner.lookup('service:current-account');
		this.currentAccount.msp = true;
		this.set('store', this.owner.lookup('service:store'));
		// Register the stubbed service
		this.owner.unregister('service:router');
		this.owner.register('service:router', RouterStub);
		this.set('router', this.owner.lookup('service:router'));
	});

	test('MSP_ENV: it renders more options dropdown', async function (assert) {
		assert.expect(2);
		this.server.loadFixtures('locations');
		this.setProperties({
			module: 'location',
			model: this.server.db.locations[1],
			config: {
				clientModel: { primaryLocationId: 1 },
				deleteCallback: sinon.spy(),
				canDelete: true
			}
		});
		await render(hbs`
			<ModuleClients::Details::MoreOptions
				@module={{this.module}}
				@model={{this.model}}
				@config={{this.config}}
			/>`
		);
		await click('.more-options-trigger');

		assert.dom('[data-test-id="edit-location"]').exists();
		assert.dom('[data-test-id="delete-location"]').exists();
	});

	test('MSP_ENV: should call markasprimary callback', async function (assert) {
		assert.expect(5);
		this.server.loadFixtures('locations');
		const successFlash = spyFlashMessage('success');
		const errorFlash = spyFlashMessage('danger');
		this.store.pushPayload(workspaceListData);
		await this.store.findAll('workspace');
		let wsRecord = this.store.peekRecord('workspace', 8);

		this.setProperties({
			module: 'location',
			model: this.server.db.locations[0],
			config: {
				clientModel: wsRecord,
				deleteCallback: sinon.spy(),
			}
		});

		await render(hbs`
			<ModuleClients::Details::MoreOptions
				@module={{this.module}}
				@model={{this.model}}
				@config={{this.config}}
			/>`
		);
		this.server.put(`/api/_/workspaces/${this.config.clientModel.id}`, () => {
			assert.ok('mark as primary api called');
			return { workspce: wsRecord };
		});
		await click('.more-options-trigger');
		await assert.dom('[data-test-id="mark-as-primary-location"]').exists();
		await click('[data-test-id="mark-as-primary-location"]');
		assert.ok(successFlash.calledOnce, 'Mark as primary api triggered');
		await render(hbs`
			<ModuleClients::Details::MoreOptions
				@module={{this.module}}
				@model={{this.model}}
				@config={{this.config}}
			/>`
		);
		this.server.put(`/api/_/workspaces/${this.config.clientModel.id}`, () => ({}), 400);
		await click('.more-options-trigger');
		await assert.dom('[data-test-id="mark-as-primary-location"]').exists();
		await click('[data-test-id="mark-as-primary-location"]');
		assert.ok(errorFlash.calledOnce, 'Mark as primary api triggered');
	});

	test('MSP_ENV: should call delete callback', async function (assert) {
		assert.expect(2);
		this.server.loadFixtures('locations');
		let modelData = await this.store.findRecord('location', 1, { adapterOptions: { clientId: 2 } });
		const dangerFlash = spyFlashMessage('danger');
		const successFlash = spyFlashMessage('success');
		this.setProperties({
			module: 'location',
			model: modelData,
			config: {
				clientModel: { primaryLocationId: 2 },
				deleteCallback: sinon.spy(),
				canDelete: true
			}
		});
		await render(hbs`
			<ModuleClients::Details::MoreOptions
				@module={{this.module}}
				@model={{this.model}}
				@config={{this.config}}
			/>`
		);
		await click('.more-options-trigger');
		await click('[data-test-id="delete-location"]');
		await click('[data-test-id="modal-submit"]');

		assert.ok(successFlash.calledOnce);

		// generic error
		await click('.more-options-trigger');
		await click('[data-test-id="delete-location"]');
		await click('[data-test-id="modal-submit"]');
		assert.ok(
			dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong'))
		);
	});

	test('MSP_ENV: should edit the record', async function (assert) {
		assert.expect(5);
		const successFlash = spyFlashMessage('success');
		const errorFlash = spyFlashMessage('danger');
		this.server.loadFixtures('locations');
		let modelData = await this.store.findRecord('location', 1, { adapterOptions: { clientId: 2 } });
		this.setProperties({
			module: 'location',
			model: modelData,
			config: {
				clientModel: { primaryLocationId: 2 },
				deleteCallback: sinon.spy(),
			}
		});
		await render(hbs`
			<ModuleClients::Details::MoreOptions
				@module={{this.module}}
				@model={{this.model}}
				@config={{this.config}}
			/>`
		);

		//validate and save
		await click('.more-options-trigger');

		await click('[data-test-id="edit-location"]');
		await fillIn('[data-test-field-name="name"] input', 'Random lengthy text '.repeat(100));
		await click('[data-test-id="modal-submit"]');
		assert.dom('.client-location-edit-modal').exists('name validation failed for max length');

		await fillIn('[data-test-field-name="name"] input', 'test');
		await click('[data-test-id="modal-submit"]');
		assert.ok(successFlash.calledOnce, 'location edit success');
		assert.dom('.client-location-edit-modal').doesNotExist();

		//error
		const ERROR_RES = {
			'description': 'Update failed',
			'errors': [{
				'field': 'name',
				'message': '{\'error\':\'The location name already exists\'}',
				'code': 'duplicate_value'
			}]
		};
		this.server.put('/api/_/locations/1', () => (ERROR_RES), 400);
		//validate
		await click('.more-options-trigger');

		await click('[data-test-id="edit-location"]');
		assert.dom('.client-location-edit-modal').exists();
		await fillIn('[data-test-field-name="name"] input', 'test');
		await click('[data-test-id="modal-submit"]');
		assert.ok(errorFlash.calledOnce, 'location edit success');

	});

test('MSP_ENV: should edit the primary location', async function (assert) {
		assert.expect(2);
		const successFlash = spyFlashMessage('success');
		this.server.loadFixtures('locations');
		let modelData = await this.store.findRecord('location', 1, { adapterOptions: { clientId: 2 } });
		this.setProperties({
			module: 'location',
			model: modelData,
			config: {
				clientModel: { primaryLocationId: 1 , metadata: { location: modelData } },
				deleteCallback: sinon.spy(),
			}
		});
		await render(hbs`
			<ModuleClients::Details::MoreOptions
				@module={{this.module}}
				@model={{this.model}}
				@config={{this.config}}
			/>`
		);

		//validate and save
		await click('.more-options-trigger');

		await click('[data-test-id="edit-location"]');
		await fillIn('[data-test-field-name="name"] input', 'Chennai New');
		this.server.put('/api/_/locations/:id', () => {
			modelData.name = 'Chennai New';
			return {
				location: modelData
			};
		});
		await click('[data-test-id="modal-submit"]');
		assert.ok(successFlash.calledOnce, 'location edit success');
		assert.equal(this.config.clientModel.metadata.location.name, 'Chennai New', 'primary location name updated');
	});

	test('MSP_ENV: should edit the record department', async function (assert) {
		assert.expect(4);
		const successFlash = spyFlashMessage('success');
		const errorFlash = spyFlashMessage('danger');
		this.server.loadFixtures('department_fields');
		this.server.loadFixtures('departments');
		let modelData = await this.store.findRecord('department', 9085, { adapterOptions: { clientId: 2 } });
		this.setProperties({
			module: 'department',
			model: modelData,
			config: {
				clientModel: { primaryLocationId: 2 },
				deleteCallback: sinon.spy(),
			}
		});
		await render(hbs`
			<ModuleClients::Details::MoreOptions
				@canShowMoreOptions={{true}}
				@module={{this.module}}
				@model={{this.model}}
				@config={{this.config}}
			/>`
		);

		//validate and save
		await click('.more-options-trigger');

		await click(`[data-test-id="edit-${this.module}"]`);
		await waitFor('[data-test-field-name="name"] input');
		await fillIn('[data-test-field-name="name"] input', 'test');
		await FormUtils.selectSingle('customFields.custom_dropdown', 1);
		await click('[data-test-id="modal-submit"]');
		assert.ok(successFlash.calledOnce, 'location edit success');
		assert.dom('.client-department-edit-modal').doesNotExist();

		//error
		const ERROR_RES = {
			'description': 'Update failed',
			'errors': [{
				'detail': {
					'message': '{\'error\':\'The location name already exists\'}',
					'code': 'duplicate_location'
				}
			}]
		};
		this.server.put('/api/_/departments/9085', () => (ERROR_RES), 400);
		//validate
		await click('.more-options-trigger');

		await click(`[data-test-id="edit-${this.module}"]`);
		assert.dom('.client-department-edit-modal').exists();
		await fillIn('[data-test-field-name="name"] input', 'test');
		await click('[data-test-id="modal-submit"]');
		assert.ok(errorFlash.calledOnce, 'location edit success');

	});
});
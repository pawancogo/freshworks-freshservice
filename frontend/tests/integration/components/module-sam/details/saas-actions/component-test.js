import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render,waitFor } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import hbs from 'htmlbars-inline-precompile';

// pages
import saasActions from 'freshservice/tests/pages/components/module-sam/sam-saas-actions';

// fixtures
import sams from 'freshservice/mirage/fixtures/sams';
import appUsers from 'freshservice/mirage/fixtures/application-users';

// Freshservice details from sams fixture is used here
let FRESHSERVICE = sams.find((app) => app.id === 2);
let AARON = appUsers.find((inst) => inst.id === 1);

module('Integration | Component | module-sam | details | users | sr-form', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);


	hooks.beforeEach(async function() {
		let store = this.owner.lookup('service:store');
		let storeRecord = store.createRecord('sam', FRESHSERVICE);
		let model = {
			sam: storeRecord
		};
		this.set('store', store);
		this.set('model', model);
		this.set('selectedUserIds', [AARON.id]);
		this.server.loadFixtures('saasActionFields');
	});

	test('it should render Service Item creation screen', async function(assert) {
		// Act
		await render(hbs`<ModuleSam::Details::SrForm @model={{model}} class="flt-right app-add"/>`);
		await saasActions.takeAction();
		// Assert
		assert.notOk(saasActions.isServiceRequestFormVisible);
		assert.ok(saasActions.isServiceItemCreateVisible);
	});

	test('it should create a Service Item successfully', async function(assert) {
		// Act
		await render(hbs`<ModuleSam::Details::SrForm @model={{model}} class="flt-right app-add"/>`);
		await saasActions.takeAction();
		await saasActions.createServiceItem();
		// Assert
		assert.notOk(saasActions.isServiceItemCreateVisible);
	});

	test('it should render Service Request form', async function(assert) {
		// Act
		await this.store.query('saasActionField', {});
		await render(hbs`<ModuleSam::Details::SrForm @model={{model}} class="flt-right app-add"/>`);
		await saasActions.takeAction();
		// Assert
		assert.notOk(saasActions.isServiceItemCreateVisible);
		assert.ok(saasActions.isServiceRequestFormVisible);
	});

	test('it should pre-populate Application Name in SR Form', async function(assert) {
		// Act
		await this.store.query('saasActionField', {});
		await render(hbs`<ModuleSam::Details::SrForm @model={{model}} class="flt-right app-add"/>`);
		await saasActions.takeAction();
		// Assert
		assert.notOk(saasActions.isServiceItemCreateVisible);
		assert.ok(saasActions.isServiceRequestFormVisible);
		assert.ok( "non-empty", saasActions.applicationNameValue);
		assert.equal(saasActions.applicationNameValue, this.model.sam.name);
	});


	skip('it should render In Progress Card when in status is InProgress', async function(assert) {
		// Act
		await this.store.query('saasActionField', {});
		await render(hbs`<ModuleSam::Details::SrForm @selectedUsers ={{selectedUserIds}} @model={{model}} class="flt-right app-add"/>`);
		await saasActions.takeAction();
		await saasActions.formUtils.selectSingle('customField.cf_app_actions_1', '0');
		saasActions.submitSrForm()
		await waitFor(".in-progress-card", { timeout: 2000 });
		// Assert
		assert.ok(saasActions.isInProgressCardVisible);
		await waitFor(".success-card", { timeout: 6000 });
		assert.ok(saasActions.isInProgressCardVisible);
		await saasActions.confirmSubmit();
	});

	test('it should render Success Card when in status is Success', async function(assert) {
		// Act
		await this.store.query('saasActionField', {});
		await render(hbs`<ModuleSam::Details::SrForm @selectedUsers ={{selectedUserIds}} @model={{model}} class="flt-right app-add"/>`);
		await saasActions.takeAction();
		// Assert
		assert.ok(saasActions.isServiceRequestFormVisible);
		assert.equal(saasActions.applicationNameValue, this.model.sam.name);
		await saasActions.formUtils.selectSingle('customField.cf_app_actions_1', '1');
		await saasActions.submitSrForm();
		assert.ok(saasActions.isSuccessCardVisible);
		await saasActions.openSr();
		assert.ok(saasActions.isSrItemLinkVisible);
	});


	test('it should render Partial Success Card when in status is PartiallySuccesful', async function(assert) {
		// Act
		await this.store.query('saasActionField', {});
		await render(hbs`<ModuleSam::Details::SrForm @selectedUsers ={{selectedUserIds}} @model={{model}} class="flt-right app-add"/>`);
		await saasActions.takeAction();
		await saasActions.formUtils.selectSingle('customField.cf_app_actions_1', '2');
		await saasActions.submitSrForm()
		// Assert
		assert.ok(saasActions.isPartialSuccessCardVisible);
		await saasActions.confirmSubmit();
	});

	test('it should render Failure Card when in status is Failure', async function(assert) {
		// Act
		await this.store.query('saasActionField', {});
		await render(hbs`<ModuleSam::Details::SrForm @selectedUsers ={{selectedUserIds}} @model={{model}} class="flt-right app-add"/>`);
		await saasActions.takeAction();
		await saasActions.formUtils.selectSingle('customField.cf_app_actions_1', '3');
		await saasActions.submitSrForm()
		assert.ok(saasActions.isFailureCardVisible);
		assert.ok(saasActions.isResendSrVisible);
		await saasActions.resendSr();
		await saasActions.confirmSubmit();
		// Assert
		assert.notOk(saasActions.isFailureCardVisible);
	});

});

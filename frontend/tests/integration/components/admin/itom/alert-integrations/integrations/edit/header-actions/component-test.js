import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setProperties } from '@ember/object';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import RIGHT_ACTIONS from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/edit/header-actions';

const STUB_CURRENT_ACCOUNT = {
	incidentEnabledWorkspaces: [],
		isSingleWsMode: true,
		isMultiWorkspaceMode: false,
		currentWorkspaceId:2
};

const STUB_CURRENT_USER = { privileges: ['view_alerts'] };

async function renderComponent(thisContext) {
	await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::Edit::HeaderActions
											@model={{this.model}}
											@advanceSettingsState={{this.advanceSettingsState}}/>`);
}
module('Integration | Component | admin | itom | alert-integrations | integrations | edit | header-actions', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		const record = this.server.create('integration');
		const integration = await this.store.findRecord('integration', record.id);
		const advanceSettingsState = { isAdvancedSettingsOpen: false };
		setProperties(this, {
			model: integration,
			advanceSettingsState: advanceSettingsState
		});
		stubCurrentUser(STUB_CURRENT_USER);
		stubCurrentAccount(STUB_CURRENT_ACCOUNT);
	});

	hooks.afterEach(async function(){
		this.owner.destroy('service:store');
	})

	test('should render rights actions in integration page', async function (assert) {
		await renderComponent();

		assert.ok(RIGHT_ACTIONS.isMoreActionsBtnPresent, 'More buttons rendered properly');
	});

	test('should open  list of actions', async function (assert) {
		await renderComponent();
		await RIGHT_ACTIONS.formUtils.selectBasicDropdown('drop-down-btn-more-dots', 'fs.common.edit');

		assert.equal(RIGHT_ACTIONS.editBtnText, this.intl.t('fs.common.edit'));

	});
	test('should open modal when we click on Edit action', async function (assert) {
		await renderComponent();
		await RIGHT_ACTIONS.formUtils.selectBasicDropdown('drop-down-btn-more-dots', 'fs.common.edit');

		assert.equal(RIGHT_ACTIONS.modalTitleText, this.intl.t('fs.ams.admin.integration.edit_integration_details'));
		assert.equal(RIGHT_ACTIONS.integrationNameText, this.model.name);

	});

	test('modal should not be closed if form is invalid', async function (assert) {
		await renderComponent();
		await RIGHT_ACTIONS.formUtils.selectBasicDropdown('drop-down-btn-more-dots', 'fs.common.edit');
		await RIGHT_ACTIONS.setIntegrationName('');
		await RIGHT_ACTIONS.clickUpdateBtn();

		assert.ok(RIGHT_ACTIONS.isModalTitlePresent, 'Modal should not Closed');

		await RIGHT_ACTIONS.setIntegrationName('test integration name');
		await RIGHT_ACTIONS.clickUpdateBtn();

		assert.notOk(RIGHT_ACTIONS.isModalTitlePresent, 'Modal should Closed');
	});

	test('modal should close and update the integration details if form is valid', async function (assert) {
		await renderComponent();
		await RIGHT_ACTIONS.formUtils.selectBasicDropdown('drop-down-btn-more-dots', 'fs.common.edit');

		await RIGHT_ACTIONS.setIntegrationName('test integration name');
		await RIGHT_ACTIONS.clickUpdateBtn();

		assert.notOk(RIGHT_ACTIONS.isModalTitlePresent, 'Modal should Closed');
	});

	test('advance settings slider modal should get open after clicking on advance settings button', async function (assert) {
		await renderComponent();
		await RIGHT_ACTIONS.clickAdvanceSettingsBtn();
		assert.ok(RIGHT_ACTIONS.isAdvanceSettingsModalOpened, 'Advance Settings Modal should open');
	});

	test('test delete functionality in right-actions component - success', async function (assert) {

		await renderComponent();
		await RIGHT_ACTIONS.formUtils.selectBasicDropdown('drop-down-btn-more-dots', 'fs.form.button.delete');

		assert.ok(RIGHT_ACTIONS.isDeleteIntegrationModalOpened, 'delete integration modal has opened');

		await RIGHT_ACTIONS.clickDeleteIntegrationSubmitBtn();

		assert.notOk(RIGHT_ACTIONS.isDeleteIntegrationModalOpened, 'delete integration modal has closed')
	});

	test('test delete functionality in right-actions component - failure', async function (assert) {

		await renderComponent();
		await RIGHT_ACTIONS.formUtils.selectBasicDropdown('drop-down-btn-more-dots', 'fs.form.button.delete');

		assert.ok(RIGHT_ACTIONS.isDeleteIntegrationModalOpened, 'delete integration modal has opened');

		this.server.abortDelete = true;

		await RIGHT_ACTIONS.clickDeleteIntegrationSubmitBtn();
		assert.ok(RIGHT_ACTIONS.isDeleteIntegrationModalOpened, 'delete integration modal has not closed')
	})
});

import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import workspace from "freshservice/utils/workspace";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import documentTemplate from "freshservice/utils/document-template";
import { stubRouter } from 'freshservice/tests/lib/stub-router';

const ESM_TEST_USER = {
	privileges: ['manage_account'],
	userData: {
		privileged_workspaces: { manage_account: [8] }
	}
};
const ESM_TEST_ACCOUNT = {
	temp_features: [],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

module('Integration | Component | admin/document-templates/esign-settings/credits/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(assert) {
		stubCurrentUser(ESM_TEST_USER);
		stubCurrentAccount(ESM_TEST_ACCOUNT);
		stubRouter();

		set(this, 'store', this.owner.lookup('service:store'));
		this.intl = this.owner.lookup('service:intl');
		set(this, 'currentAccount', this.owner.lookup('service:current-account'));
		set(this, 'currentUser', this.owner.lookup('service:current-user'));
		this.router = this.owner.lookup('service:router');

		set(this, 'sinon', getSinonContext());
		this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/8/');
		this.sinon.stub(documentTemplate, 'workspaceIdFromUrl').returns('8');

		this.store.pushPayload(workspaceListData);
		await this.store.findAll('workspace');
		let wsRecord = this.store.peekRecord('workspace', 8);
		this.server.create('workspace', { id: 8, name: wsRecord.name });

		this.showUsageInfoModal = true;
		this.hideUsageInfoModal = () => {
			assert.ok(true, 'hideUsageInfoModal action is called');
		};
		this.subscriptionUrl = '/subscription';
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
		<Admin::DocumentTemplates::EsignSettings::Credits::Usage
			@showUsageInfoModal = {{this.showUsageInfoModal}}
			@hideUsageInfoModal = {{this.hideUsageInfoModal}}
			@subscriptionUrl    = {{this.subscriptionUrl}}
		/>`);
	}

	test('Analytics widget is shown for both local and global workspace', async function(assert) {
		await renderComponent();

		assert.dom('[data-test-id="local-ws-container"] .container-title').hasText(this.intl.t('fs.module_admin.document_templates.workspace_specific_info', {workspace_name: 'HR Admin'}));
		assert.dom('[data-test-id="local-ws-container"] .iframe-wrapper iframe').exists('Local workspace analytics widget is shown');
		
		assert.dom('[data-test-id="global-ws-container"] .container-title').hasText(this.intl.t('fs.module_admin.document_templates.all_workspace_info', {workspace_name: 'HR Admin'}));
		assert.dom('[data-test-id="global-ws-container"] .iframe-wrapper iframe').exists('All workspaces analytics widget is shown');

		assert.dom('[data-test-id="sign-credit-info"] .info-ques').hasText(this.intl.t('fs.module_admin.document_templates.signature_credit_consume'));
		assert.dom('[data-test-id="sign-credit-info"] .info-ans').hasText(this.intl.t('fs.module_admin.document_templates.sign_credit_info') +' '+ this.intl.t('fs.common.learn_more'));
	});

	test('Only local workspace widget is shown for single workspace mode', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: true,
			currentWorkspaceId: 8
		});
		await renderComponent();

		assert.dom('[data-test-id="local-ws-container"]').isVisible();
		assert.dom('[data-test-id="global-ws-container"]').doesNotExist();
	});

	test('Error toast is shown if the api fails to load analytics data', async function(assert) {
		this.server.fetchUsageError = true;

		let errorToastSpy = spyFlashMessage("danger");
		await renderComponent();

		assert.ok(
			errorToastSpy.calledWithExactly(this.intl.t("fs.errors.something_went_wrong")),
		);
	});

});

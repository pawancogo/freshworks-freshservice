import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import breadCrumb from 'freshservice/tests/pages/components/ui-components/workspace/breadcrumb';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";

const ESM_TEST_ACCOUNT = {
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

module('Integration | Component | admin | itom | alert-integrations | integrations | advanced-settings', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);


	hooks.beforeEach( async function () {
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload(workspaceListData);
		const record = this.server.create('integration');
		stubCurrentAccount({
			...ESM_TEST_ACCOUNT,
			currentWorkspaceId: 1,
			hasOrIsOldSandboxAccount: false,
		});
		const stub = sinon.stub();
		const integration = await this.store.findRecord('integration', record.id);
		this.setProperties({
			model: {id: record.id},
			advancedSettings: integration.advanced_settings,
			updateReopenInterval: stub,
			navigateToIntegrationsList: () => {},
			navigateToIntegrationDetails: () => {},
			navigateToServiceDetails: () => {}
		});
		this.set('loadAdvancedSettings', {
			last: {
			  isFinished: true
			}
		}); 
	});

	hooks.afterEach(function(){
		this.owner.destroy('service:store');
	})

	test('Should render the breadcrumb properly', async function (assert) {
		await render (hbs `<Admin::Itom::AlertIntegrations::Integrations::AdvancedSettings 
			@model={{this.model}} 
			@navigateOnSuccess={{this.navigateToIntegrationsList}} 
			@navigateOnCancel={{this.navigateToIntegrationDetails}}
			@navigateToServiceDetails={{this.navigateToServiceDetails}} />`);
		assert.ok(breadCrumb.globalWorkspace);
		assert.dom('[data-test-id="alert-int-name"]').exists('last level breadcrumb rendered properly');
	})
})
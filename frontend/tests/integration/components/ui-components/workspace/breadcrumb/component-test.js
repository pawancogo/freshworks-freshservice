import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import breadCrumb from 'freshservice/tests/pages/components/ui-components/workspace/breadcrumb';


module('Integration | Component | ui-components/workspace/breadcrumb', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		this.store = this.owner.lookup('service:store');
		this.store.pushPayload(workspaceListData);
	});

	test('should render breadcrumb component with Admin', async function(assert) {
		stubCurrentAccount({currentWorkspaceId: 1, isSingleWsMode: true, features: ['msp_plugin'] });
		await render(hbs`<UiComponents::Workspace::Breadcrumb/>`);
		assert.ok(breadCrumb.adminLink);
	});

	test('should render breadcrumb component with custom Workspace', async function(assert) {
		stubCurrentAccount({currentWorkspaceId: 8, isSingleWsMode: false });
		await render(hbs`<UiComponents::Workspace::Breadcrumb/>`);
		assert.ok(breadCrumb.customWorkspace);
	});

	test('should render breadcrumb component with global Workspace', async function(assert) {
		stubCurrentAccount({ currentWorkspaceId: 1, isSingleWsMode: false });
		await render(hbs`<UiComponents::Workspace::Breadcrumb/>`);
		assert.ok(breadCrumb.globalWorkspace);
	});
});

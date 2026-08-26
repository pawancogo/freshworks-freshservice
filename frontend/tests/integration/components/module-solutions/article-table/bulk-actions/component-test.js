import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Solutions from 'freshservice/tests/pages/components/module-solutions/common';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
module('Integration | Component | module-solutions/article-table/bulk-actions', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);

  const STUB_ACCOUNT = {
    temp_features: [],
    features: ["publish_solution"],
    isMultiWorkspaceMode: true
  };
  const ESM_TEST_USER = {
    userData: {
      privileged_workspaces: { publish_solution: [12] }
    },
    privileges: ['publish_solution']
  };
  hooks.beforeEach(async function(){

    this.server.loadFixtures('categories');
    this.server.loadFixtures('folders');
    this.server.loadFixtures('articles');
  
    this.set('store', this.owner.lookup('service:store'));
    this.set('model', { article: await this.store.findRecord('article', 1) });

    this.server.create('workspace', 'asDraftWs');
    this.store.pushPayload({'workspaces': this.server.db.workspaces, 'folders': this.server.db.folders});

    stubCurrentAccount(STUB_ACCOUNT);
    stubCurrentUser(ESM_TEST_USER);
  });

  hooks.afterEach(async function() {
		this.store.unloadAll('workspace');
	});

  test('Should show the warning tag when change the article to "in setup" workspace folder', async function(assert) {
    stubCurrentAccount({
			isMultiWorkspaceMode: false,
      features: ["publish_solution"]
		});
    await this.store.pushPayload({ workspace: workspaceListData.workspaces.filter((workspace) => workspace.state == 'draft') });
    const records = await this.store.findAll('article');
    let selectedRows = [...records.toArray()];
    let category = await selectedRows[0].category;
    let workspace = await this.store.findRecord('workspace', 23);
    category.set('workspace', workspace);
    this.set('selectedRows', selectedRows);
    await render(hbs`
      <ModuleSolutions::ArticleTable::BulkActions
      @model              = {{this.model}}
      @selectedRows       = {{this.selectedRows}}
      @isAnySelected      = {{1}}
      @isSelectAllEnabled = {{true}}
      @clearSettings      = {{resetSelectionCallback}} />
    `);
    await Solutions.table.bulkActions.clickChangeStatus();
    await Solutions.table.bulkActions.selectPublishStatus();
    assert.ok(Solutions.table.bulkActions.publishInfoBanner, 'Publish info banner is visible');
  });

  test('Should show the warning tag when change the article to draft workspace folder on status update', async function(assert) {
    stubCurrentAccount({
			isMultiWorkspaceMode: false,
      temp_features: [],
      features: ["publish_solution"]
		});
    await this.store.pushPayload({ workspace: workspaceListData.workspaces.filter((workspace) => workspace.state == 'draft') });
    const records = await this.store.findAll('article');
    let selectedRows = [...records.toArray()];
    let category = await selectedRows[0].category;
    let workspace = await this.store.findRecord('workspace', 23);
    category.set('workspace', workspace);
    this.set('selectedRows', selectedRows);
    await render(hbs`
      <ModuleSolutions::ArticleTable::BulkActions
      @model              = {{this.model}}
      @selectedRows       = {{this.selectedRows}}
      @isAnySelected      = {{1}}
      @isSelectAllEnabled = {{true}}
      @clearSettings      = {{resetSelectionCallback}} />
    `);
    await Solutions.table.bulkActions.clickChangeStatus();
    await Solutions.table.bulkActions.selectPublishStatus();
    assert.ok(Solutions.table.bulkActions.publishInfoBanner, 'Publish info banner is visible');
  });
});

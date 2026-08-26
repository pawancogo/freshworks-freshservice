import { module, test } from 'qunit';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { t } from 'ember-intl/test-support';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import Folder from 'freshservice/tests/pages/components/module-solutions/folder';

const MULTILINGUAL_ACCOUNT = {
	features: ["kbase_multilingual"],
  isSolutionFolderHierarchyAllowed: false
};

const MOCK_META_DATA = {
  articles_count: 7,
  count: 4,
  current_page: 1,
  folders_count: 0,
  managed_by:  1,
  per_page: 30,
  total_pages: 1
}
module('Integration | Component | module-solutions/article-table/table-header/folder-meta', function(hooks) {

	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks,{
    fs: {
			common: {
				agent_in_specific_workspaces: "Agents in {workspaces} workspaces"
			}
		}
  });

	hooks.beforeEach(async function() {
    this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('folders', 'workspaces', 'categories');
	});

  async function renderComponent(){
    return render(
      hbs`<ModuleSolutions::ArticleTable::TableHeader::FolderMeta
      @folder={{this.model}}
      @meta={{this.meta}}
      />`)
  }

  test('Should render the folder visibility value', async function(assert) {
    stubCurrentAccount(MULTILINGUAL_ACCOUNT);
    this.model = await this.store.findRecord('folder', 3);
    // inject some MOCK data for meta to render this component.
    this.meta = MOCK_META_DATA;
    await renderComponent();

    assert.equal(Folder.folderMeta.folderVisibilityValue, `Support Team`, 'Should show the folder visibility value as expected');
	});

  test('Should render the folder visibility with workspaces when folder has AGENT_SPECIFIC_WS_VISIBILITY', async function(assert) {
    stubCurrentAccount(MULTILINGUAL_ACCOUNT);
    this.model = await this.store.findRecord('folder', 1);
    // inject some MOCK data for meta to render this component.
    this.meta = MOCK_META_DATA;
    const workspace = await this.store.findRecord('workspace', this.model.workspaceId);
    setProperties(this, {
      // Here we should have visibility "7" to fulfil the AGENT_SPECIFIC_WS_VISIBILITY condition
      'model.visibility': "7",
      'model.workspaceIds': [8]
    })

    await renderComponent();

    assert.equal(Folder.folderMeta.folderVisibilityValue, `Agents in ${workspace.name} workspaces`, 'Should show the folder visibility with workspace as expected');
	});

	test('MSP_ENV: should render visibility - contact groups with global client for contact group visibility', async function(assert) {
		stubCurrentAccount({
			msp: true,
			isSolutionFolderHierarchyAllowed: true
		});
		this.model = await this.store.findRecord('folder', 5);
		this.meta = MOCK_META_DATA;
		await renderComponent();

		assert.equal(Folder.folderMeta.metaVisibility.label.text, `${t('fs.solutions.folder.form.visibility_label')}:`, 'renders meta visibility label');
		assert.equal(Folder.folderMeta.metaVisibility.value.text, 'Support Team', 'renders folder visibility value');
	});
	test('MSP_ENV: should render visibility - contact groups along with workspace name for contact group visibility', async function(assert) {
		stubCurrentAccount({
			msp: true,
			isSolutionFolderHierarchyAllowed: true
		});
		this.model = await this.store.findRecord('folder', 12);
		const workspace = await this.store.findRecord('workspace', this.model.requesterGroupIds[0].workspace_id);
		this.meta = MOCK_META_DATA;
		await renderComponent();

		assert.equal(Folder.folderMeta.metaVisibility.value.text, `Support Team (${workspace.name})`, 'renders folder visibility contact groups value');
	});
	test('MSP_ENV: should render visibility - agent groups along with workspace name for contact group visibility', async function(assert) {
		stubCurrentAccount({
			msp: true,
			isSolutionFolderHierarchyAllowed: true
		});
		this.model = await this.store.findRecord('folder', 4);
		this.meta = MOCK_META_DATA;
		await renderComponent();

		assert.equal(Folder.folderMeta.metaVisibility.value.text, this.model.groupIds[0].name, 'renders folder visibility agent groups value');
	});

	test('should show portals metadata and view-portals when multiportal feature is enabled', async function(assert) {
		assert.expect(2);
		stubCurrentAccount({
			features: ['multiple_portals_itsm'],
			temp_features: ['esm_multiple_portals_itsm'],
			hasMultiplePortals: true,
			isSolutionFolderHierarchyAllowed: true
		});
		this.model = await this.store.findRecord('folder', 1);
		this.meta = MOCK_META_DATA;

		await this.store.findAll('category');
		const category = this.store.peekRecord('category', this.model.categoryId);
		category.set('workspaceId', 8);

		this.workspaceListItems = [{
			id: 8,
			supportPortals: [
				{ id: '1', name: 'Main Portal', logo: null },
				{ id: '2', name: 'HR Portal', logo: null }
			]
		}];

		await render(
			hbs`<ModuleSolutions::ArticleTable::TableHeader::FolderMeta
				@folder={{this.model}}
				@meta={{this.meta}}
				@workspaceListItems={{this.workspaceListItems}}
			/>`
		);

		assert.dom('[data-test-id="meta-portals"]').exists('portals metadata is displayed');
		assert.dom('[data-test-id="view-portals"]').exists('portals view component is shown when filtered options have items');
	});

	test('MSP_ENV: should render visibility - all users', async function(assert) {
		stubCurrentAccount({
			msp: true,
			isSolutionFolderHierarchyAllowed: true
		});
		this.model = await this.store.findRecord('folder', 1);
		this.meta = MOCK_META_DATA;
		await renderComponent();

		assert.equal(Folder.folderMeta.metaVisibility.value.text, t('fs.common.all'), 'renders folder visibility all users value');
	});
});


import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from "freshservice/tests/lib/intl";
import deleteConfirmationModal from 'freshservice/tests/pages/components/admin/servicebot/settings/delete-confirmation-modal';

module('Integration | Component | admin/servicebot/settings-page/delete-confirmation-modal', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	function renderComponent(){
		return render(hbs`
				<Admin::Servicebot::SettingsPage::DeleteConfirmationModal
					@showDeleteConfirmation={{this.showDeleteConfirmation}}
					@onModalClose={{this.onModalClose}}
					@onModalSubmit={{this.onDeleteModalSubmit}}
					@featureTitles={{this.featureTitles}}
					@workspaceId={{this.workspaceId}}
					@workspaceLength={{this.workspaceLength}}
					@workspaceName={{this.workspaceName}}
					@appName={{this.appName}}
					@isMultiSlackWorkspaceApplicable={{this.isMultiSlackWorkspaceApplicable}}
					@routeAppName={{this.routeAppName}}
				/>
			`);
	}

	hooks.beforeEach(function(){
		this.showDeleteConfirmation = true;
		this.onModalClose = ()=>{/*do nothing*/};
		this.onModalSubmit = ()=>{/*do nothing*/};
		this.featureTitles = ['test1', 'test2'];
		this.intl = this.owner.lookup('service:intl');
		this.isMultiSlackWorkspaceApplicable = false;
		this.routeAppName = undefined;
	})

  test('it should render expected feature titles', async function(assert) {

		await renderComponent();
		const renderedFeaturesList = deleteConfirmationModal.featuresTitles.map(feature=>feature.title);
		assert.deepEqual(renderedFeaturesList, this.featureTitles, 'should render expected feature titles');

  });

  test('it should render expected modal content for uninstall app', async function(assert) {

		await renderComponent();

    assert.ok(deleteConfirmationModal.isVisible, 'it renders delete confirmation modal');
		assert.equal(deleteConfirmationModal.titleText, this.intl.t('fs.common.uninstall'), 'should render expected title text');
		assert.ok(deleteConfirmationModal.alert.isVisible, 'should render alert text');
		assert.equal(deleteConfirmationModal.alert.text, this.intl.t('fs.common.important'), 'should render expected alert text');
    assert.equal(deleteConfirmationModal.descriptionText, this.intl.t('fs.msteams.uninstall_confirmation_msg'), 'should render expected confirmation message');
    assert.equal(deleteConfirmationModal.submitText, this.intl.t('fs.common.uninstall'), 'should render expected uninstall message');
  });

	module('multi-workspace', function(hooks){
		hooks.beforeEach(function(){
			this.appName = "slack";
			this.workspaceLength = 4;
			this.workspaceId = 12; //workspace delete content is rendered if workspaceId is passed
			this.workspaceName = 'Workspace1';
			this.isMultiSlackWorkspaceApplicable = true;
		});

		test('it should render expected modal content for multiworkspace uninstall app', async function(assert) {
			this.workspaceId = null //Resetting workspace id so global uninstall modal content will be displayed

			await renderComponent();

			assert.equal(deleteConfirmationModal.titleText, this.intl.t('fs.servicebot.workspaces.uninstall_x_app', { app: this.appName }), 'should render expected title text');
			assert.notOk(deleteConfirmationModal.alert.isVisible, 'should not render alert text');
      assert.equal(deleteConfirmationModal.descriptionText, this.intl.t('fs.servicebot.workspaces.uninstall_description_text', { workspaceLength: this.workspaceLength }), 'should render expected confirmation message');
      assert.equal(deleteConfirmationModal.submitText, this.intl.t('fs.common.uninstall'), 'should render expected submit button text');
		});

		test('it should render expected modal content for workspace delete', async function(assert) {

			await renderComponent();

			assert.equal(deleteConfirmationModal.titleText, this.intl.t('fs.servicebot.workspaces.remove_x_workspace', { workspaceName: this.workspaceName }), 'should render expected workspace title');
      assert.notOk(deleteConfirmationModal.alert.isVisible, 'should not render alert text');
      assert.equal(deleteConfirmationModal.descriptionText, this.intl.t('fs.servicebot.workspaces.delete_ws_description_text', { featuresLength: this.featureTitles.length }), 'should render expected workspace confirmation message');
      assert.equal(deleteConfirmationModal.descriptionFooter, this.intl.t('fs.servicebot.workspaces.delete_ws_description_footer'), 'should render expected workspace description footer message');
      assert.equal(deleteConfirmationModal.submitText, this.intl.t('fs.common.remove'), 'should render expected workspace submit button text');
		});

		test('it should render expected description footer content when no features are enabled', async function(assert) {
			this.featureTitles = []; //Resetting enabled feature titles

			await renderComponent();

      assert.equal(deleteConfirmationModal.descriptionFooter, this.intl.t('fs.servicebot.workspaces.delete_ws_no_enabled_feature_msg'), 'should render expected workspace description footer message');
		});
	});

	module('gchat', function (hooks) {
		hooks.beforeEach(function () {
			this.isMultiSlackWorkspaceApplicable = false;
			this.routeAppName = 'gchat';
		});

		test('it uses gchat uninstall copy and hides the Important alert', async function (assert) {
			await renderComponent();
			assert.equal(
				deleteConfirmationModal.titleText,
				this.intl.t('fs.gchat.uninstall_modal_title'),
				'title'
			);
			assert.notOk(deleteConfirmationModal.alert.isVisible, 'no Important strip for gchat');
			assert.equal(
				deleteConfirmationModal.descriptionText,
				this.intl.t('fs.gchat.uninstall_confirmation_msg'),
				'description'
			);
			assert.equal(deleteConfirmationModal.submitText, this.intl.t('fs.common.uninstall'), 'submit');
		});
	});
});

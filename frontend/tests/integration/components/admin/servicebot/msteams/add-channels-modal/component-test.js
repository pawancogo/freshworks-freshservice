import { module, test } from 'qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { CHANNELS_SELECTION_LIMIT } from 'freshservice/constants/admin/servicebot/msteams';
import AddChannelsModal from 'freshservice/tests/pages/components/admin/servicebot/msteams/add-channels';
import MultiColumnListPage from 'freshservice/tests/pages/components/ui-components/multi-column-list';

module('Integration | Component | admin/servicebot/msteams/add-channels-modal', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	function renderComponent(){
		return render(hbs`<Admin::Servicebot::Msteams::AddChannelsModal
									@showModal = {{this.showModal}}
									@toggleModal = {{this.toggleModal}}
								/>`);
	}

	function getTeamsRowTitle(parent){
		const whitelistedGroups = parent.msteamsGroups.filterBy('isWhitelisted');
			if(whitelistedGroups?.length){
					return `${parent.name}(${whitelistedGroups.length})`;
			}
			return parent.name;
	}

	hooks.beforeEach(function(){
		this.showModal=true;
		this.server.loadFixtures('servicebot/msteams-group-parents');
		this.server.loadFixtures('servicebot/msteam-groups');
		this.server.loadFixtures('servicebot/whitelisted-groups');
		this.store = this.owner.lookup('service:store');
		this.toggleModal = () => {/*do nothing */};
	});

  test('it should render add channels modal', async function(assert) {
    await renderComponent();
		assert.ok(AddChannelsModal.isVisible, 'should render add channels modal');
  });

	test('it should not render add channels modal if showModal is false', async function(assert) {
    this.showModal=false;
		await renderComponent();
		assert.notOk(AddChannelsModal.isVisible, 'should not render add channels modal');
  });

	test('it should render expected rows in teams column', async function(assert) {
		await renderComponent();
		const groupParents = this.store.peekAll('msteams-group-parent')
		const expectedRowsTitles = groupParents.map(parent=>{
			return getTeamsRowTitle(parent);
		});
		const teamsColumn = MultiColumnListPage.columns[0];
		const rowsTitles = teamsColumn.rows.map(row=>row.button.title);
		assert.deepEqual(rowsTitles, expectedRowsTitles, 'should render expected rows');
  });

	test('it should render expected count in footer', async function(assert) {
		await renderComponent();
		const groups = this.store.peekAll('msteams-group');
		const whitelistedGroups = groups.filterBy('isWhitelisted');
		const translationParams = {
			selectedCountClass:'',
			selectedCount: whitelistedGroups.length,
			selectionLimit: CHANNELS_SELECTION_LIMIT
		}
		assert.equal(AddChannelsModal.footerSummaryText ,this.intl.t('fs.servicebot.x_of_y_channels_selected', translationParams), 'should render expected rows');
  });

	test('it should render expected rows in channels column', async function(assert) {
		await renderComponent();
		const teamsColumn = MultiColumnListPage.columns[0];
		await teamsColumn.rows[0].button.click();
		await settled();
		const groupParent = this.store.peekAll('msteams-group-parent').firstObject;
		const expectedRows = groupParent.msteamsGroups.map(group=>group.name);
		const channelsColumn = MultiColumnListPage.columns[1];
		const renderedRows = channelsColumn.rows.map(row=>row.checkbox.title);
		assert.deepEqual(renderedRows, expectedRows, 'should render expected rows in channels column');
  });

	test('it should render empty state in channels column', async function(assert) {
		await renderComponent();
		const channelsColumn = MultiColumnListPage.columns[1];
		assert.ok(channelsColumn.emptyMessage.isVisible, 'should render empty state in channels column');
  });

	test('it should disable update button when unchanged', async function(assert) {
		await renderComponent();
		const teamsColumn = MultiColumnListPage.columns[0];
		await teamsColumn.rows[0].button.click();
		await settled();
		assert.ok(AddChannelsModal.updateButton.isDisabled, 'Should disable update button initially');
		const channelsColumn = MultiColumnListPage.columns[1];
		const row = channelsColumn.rows[0];
		await row.checkbox.input.click();
		assert.notOk(AddChannelsModal.updateButton.isDisabled, 'Should enable update button when there are changes');
		await row.checkbox.input.click();
		assert.ok(AddChannelsModal.updateButton.isDisabled, 'Should disable update button when no changes');
  });

	test('it should flash success message and close modal on update channels', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const sinon = getSinonContext();
		sinon.stub(this, 'toggleModal');
		await renderComponent();
		const teamsColumn = MultiColumnListPage.columns[0];
		await teamsColumn.rows[0].button.click();
		await settled();
		const channelsColumn = MultiColumnListPage.columns[1];
		const row = channelsColumn.rows[0];
		await row.checkbox.input.click();
		await AddChannelsModal.updateButton.click();
		assert.ok(successFlash.calledOnce, 'should flash message on update channels');
		assert.ok(this.toggleModal.calledOnce, 'should close modal after update successful');
  });

	test('it should clear changes on closing the modal', async function(assert) {
		await renderComponent();
		const teamsColumn = MultiColumnListPage.columns[0];
		await teamsColumn.rows[0].button.click();
		await settled();
		const channelsColumn = MultiColumnListPage.columns[1];
		const row = channelsColumn.rows[0];
		await row.checkbox.input.click();
		const groups = this.store.peekAll('msteams-group');
		const whitelistedGroupsBeforeCancel = groups.filterBy('isWhitelisted');
		await AddChannelsModal.clickCancelButton();
		const whitelistedGroupsAfterCancel = groups.filterBy('isWhitelisted');
		assert.notEqual(whitelistedGroupsBeforeCancel.length, whitelistedGroupsAfterCancel.length, 'should clear changes on closing the modal')
  });

	test('it should show empty message when no teams found', async function(assert) {
		this.server.get('/api/_/servicebot/msteams-group-parents', ()=>new Response(200, {}, {msteams_groups: []}));

		await renderComponent();
		assert.equal(AddChannelsModal.emptyStateText, this.intl.t('fs.msteams.no_teams_available'), 'should show empty message');
  });

	test('it should show error message when unable to get teams', async function(assert) {
		this.server.get('/api/_/servicebot/msteams-group-parents', {}, 500);

		await renderComponent();
		assert.equal(AddChannelsModal.emptyStateText, this.intl.t('fs.msteams.unable_to_get_teams'), 'should show error message');
  });

	test('it should show error message when unable to get whitelisted groups', async function(assert) {
		this.server.get('/api/_/servicebot/whitelisted-groups', {}, 500);
		await renderComponent();
		assert.equal(AddChannelsModal.emptyStateText, this.intl.t('fs.msteams.unable_to_get_teams'), 'should show error message');
  });

	test('it should show error message when unable to get groups', async function(assert) {
		this.server.get('/api/_/servicebot/msteams-groups', {}, 500);
		await renderComponent();
		const teamsColumn = MultiColumnListPage.columns[0];
		await teamsColumn.rows[0].button.click();
		await settled();
		const channelsColumn = MultiColumnListPage.columns[1];
		assert.equal(channelsColumn.errorMessage, this.intl.t('fs.msteams.unable_to_get_channels'), 'should show error message');
  });

	test('it should show error message when unable to update channels', async function(assert) {
		this.server.put('/api/_/msteams', {}, 500);
		const dangerMessage = spyFlashMessage('danger');
		await renderComponent();
		const teamsColumn = MultiColumnListPage.columns[0];
		await teamsColumn.rows[0].button.click();
		await settled();
		const channelsColumn = MultiColumnListPage.columns[1];
		const row = channelsColumn.rows[0];
		await row.checkbox.input.click();
		await AddChannelsModal.updateButton.click();
		assert.ok(dangerMessage.calledOnce, 'should show error message when unable to update channels');
  });

	test('it should render channel limit reached error in footer', async function(assert) {
		await renderComponent();
		const teamsColumn = MultiColumnListPage.columns[0];
		await teamsColumn.rows[0].button.click();
		await settled();
		const channelsColumn = MultiColumnListPage.columns[1];
		const unCheckedRow = channelsColumn.rows.findOneBy('checkbox.input.isChecked', false);
		await unCheckedRow.checkbox.input.click();
		await AddChannelsModal.updateButton.click();
		const groups = this.store.peekAll('msteams-group');
		let whitelistedGroups = groups.filterBy('isWhitelisted');

		let translationParams = {
			selectedCountClass:'max-count-error',
			selectedCount: whitelistedGroups.length,
			selectionLimit: CHANNELS_SELECTION_LIMIT
		}

		assert.equal(AddChannelsModal.footerSummaryText ,this.intl.t('fs.servicebot.x_of_y_channels_selected', translationParams), 'should highlight count in red colour');
		assert.ok(AddChannelsModal.isSelectionLimitErrorVisible, 'should render channel limit reached error in footer');

		await unCheckedRow.checkbox.input.click();
		whitelistedGroups = groups.filterBy('isWhitelisted');

		translationParams ={
			...translationParams,
			selectedCountClass:'',
			selectedCount: whitelistedGroups.length
		};

		assert.notOk(AddChannelsModal.isSelectionLimitErrorVisible, 'should remove channel limit reached error after making it under the limit');
		assert.equal(AddChannelsModal.footerSummaryText, this.intl.t('fs.servicebot.x_of_y_channels_selected', translationParams), 'should not highlight count in red colour after making it under the limit');
  });
});

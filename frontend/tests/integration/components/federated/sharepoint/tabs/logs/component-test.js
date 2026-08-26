import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import SharepointPage from 'freshservice/tests/pages/components/federated/sharepoint';
import { SharepointLogs, SharepointLog } from 'freshservice/Class/federated-search/sharepoint-logs';
import MOCK_SYNC_HISTORIES from 'freshservice/mirage/fixtures/sync-history'
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTranslations } from 'freshservice/tests/lib/intl';

const ESM_TEST_ACCOUNT = {
	temp_features: [],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 8
};

module('Integration | Component | federated/sharepoint/tabs/logs', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  test('it should render the logs tab', async function(assert) {
		this.syncHistories = [];

    await render(hbs`
      <Federated::Sharepoint::Tabs::Logs
				syncHistories = {{this.syncHistories}}
			/>`);

    assert.ok(SharepointPage.logsTab.isVisible, 'should render sharepoint logs tab')
  });

	test('it should display empty state', async function(assert) {
		this.syncHistories = [];

    await render(hbs`
      <Federated::Sharepoint::Tabs::Logs
				syncHistories = {{this.syncHistories}}
			/>`);

    assert.ok(SharepointPage.logsTab.isEmptyStateVisible, 'should display empty state')
  });

	test('it should display logs', async function(assert) {

		this.syncHistories = MOCK_SYNC_HISTORIES.sync_history; //contains 6 histories
		this.lastSyncInfo = MOCK_SYNC_HISTORIES.meta.last_sync;

    await render(hbs`
      <Federated::Sharepoint::Tabs::Logs
				@syncHistories = {{this.syncHistories}}
        @lastSyncInfo = {{this.lastSyncInfo}}
			/>`);

		//only 5 should be visible as syncing states are ignored
    assert.equal(SharepointPage.logsTab.tableRows.length,5,'should display log records')
  });

  test('it should show log details for failed sync', async function(assert) {
		stubCurrentAccount({ ...ESM_TEST_ACCOUNT, temp_features: ['mee_sharepoint_sync_logs'] });
		this.syncHistories = new SharepointLogs(this, MOCK_SYNC_HISTORIES.sync_history); //contains 6 histories
		this.lastSyncInfo = new SharepointLog(this, MOCK_SYNC_HISTORIES.meta.last_sync);

    await render(hbs`
      <Federated::Sharepoint::Tabs::Logs
				@syncHistories = {{this.syncHistories}}
        @lastSyncInfo = {{this.lastSyncInfo}}
			/>`);

    // Using index 3 since this is the partially successful sync record which is new in the mock data.
    assert.equal(SharepointPage.logsTab.tableRows[3].syncStatusBadge.text, this.intl.t('fs.federated.sharepoint.partially_successful'), 'should display partially successful status badge')
		assert.ok(SharepointPage.logsTab.tableRows[3].viewDetailsButton.isVisible, 'should display view details button')
    await SharepointPage.logsTab.tableRows[3].viewDetailsButton.click();
    // If the sync histories has records of any status, view details button will be visible.
    assert.ok(SharepointPage.logsTab.tableRows[3].viewDetailsButton.isVisible, 'should display log details')
  });

  test('should disable view details button for successful/failed sync with no documents', async function(assert) {
		stubCurrentAccount({ ...ESM_TEST_ACCOUNT, temp_features: ['mee_sharepoint_sync_logs'] });
		this.syncHistories = new SharepointLogs(this, MOCK_SYNC_HISTORIES.sync_history);
		this.lastSyncInfo = new SharepointLog(this, MOCK_SYNC_HISTORIES.meta.last_sync);

    await render(hbs`
      <Federated::Sharepoint::Tabs::Logs
				@syncHistories = {{this.syncHistories}}
        @lastSyncInfo = {{this.lastSyncInfo}}
			/>`);

    // Using index 4 since the sync is successful but no documents were added, deleted or modified so we need to disable the view details button.
    assert.equal(SharepointPage.logsTab.tableRows[4].syncStatusBadge.text, this.intl.t('fs.common.successful'), 'should display successful status badge')
		assert.ok(SharepointPage.logsTab.tableRows[4].viewDetailsButton.isVisible, 'should display view details button')
		assert.ok(SharepointPage.logsTab.tableRows[4].viewDetailsButton.disabled, 'view details button should be disabled')
  });
});

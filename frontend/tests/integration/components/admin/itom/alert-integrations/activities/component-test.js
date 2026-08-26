import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { selectChoose } from 'ember-power-select/test-support/helpers'
import { setupTranslations } from 'freshservice/tests/lib/intl';
import DebugLogsPage from 'freshservice/tests/pages/components/admin/itom/alert-integrations/activities'

const DEBUG_LOGS_COUNT = 20;
module('Integration | Component | admin | itom | alert-integrations | activities', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	function getFilteredLogs(filterValue) {
		return this.server.db.debugLogs.filter(log => log.payload.model_properties.id === filterValue)
	}

	hooks.beforeEach(async function () {
		this.server.loadFixtures('sources');
		this.store = this.owner.lookup('service:store');
		this.server.createList('debug-log', DEBUG_LOGS_COUNT)
	})

	test('it renders', async function (assert) {
		await render(hbs`<Admin::Itom::AlertIntegrations::Activities />`);

		assert.ok(DebugLogsPage.filterBtn.isPresent, 'Activities page is loaded properly')
		assert.equal(DebugLogsPage.activitiesContainer.activities.length, DEBUG_LOGS_COUNT, 'All debug logs are displayed')
	});

	test('should filter the logs based on the filter', async function (assert) {
		await render(hbs`<Admin::Itom::AlertIntegrations::Activities />`);

		const debugLog = this.server.db.debugLogs[0];
		await basicDropdownClickTrigger();
		assert.ok(DebugLogsPage.applyFilter.isPresent, "Apply Filter button is present")
		assert.ok(DebugLogsPage.applyFilter.isDisabled, "Apply Filter button is disabled")
		await selectChoose('.filter-inner-container', debugLog.payload.model_properties.name);
		assert.notOk(DebugLogsPage.applyFilter.isDisabled, "Apply Filter button is enabled");
		await DebugLogsPage.applyFilter.click();
		assert.equal(DebugLogsPage.activitiesContainer.activities.length, getFilteredLogs.call(this, debugLog.payload.model_properties.id).length, "Filter applied successfully")
		assert.ok(DebugLogsPage.filterIndicator.isPresent, "Filter indicator is displayed");
	})

	test('should search the integration and check apply filter should be enabled', async function (assert) {
		await render(hbs`<Admin::Itom::AlertIntegrations::Activities />`);

		const debugLog = this.server.db.debugLogs[0];
		await DebugLogsPage.searchAndSelectIntegration(debugLog.payload.model_properties.name);
		assert.notOk(DebugLogsPage.applyFilter.isDisabled, "Apply Filter button is enabled");
		await DebugLogsPage.applyFilter.click();
		assert.equal(DebugLogsPage.activitiesContainer.activities.length, getFilteredLogs.call(this, debugLog.payload.model_properties.id).length, "Searched integration and applied filter successfully")
	})

	test('should reset the filter and all logs should be displayed', async function (assert) {
		await render(hbs`<Admin::Itom::AlertIntegrations::Activities />`);

		const debugLog = this.server.db.debugLogs[0];
		await DebugLogsPage.selectIntegration(debugLog.payload.model_properties.name);
		await DebugLogsPage.applyFilter.click();
		assert.equal(DebugLogsPage.activitiesContainer.activities.length, getFilteredLogs.call(this, debugLog.payload.model_properties.id).length, "Filter applied successfully")
		await DebugLogsPage.clearFilter.click();
		assert.equal(DebugLogsPage.activitiesContainer.activities.length, DEBUG_LOGS_COUNT, "Filter cleared successfully")
	})
});

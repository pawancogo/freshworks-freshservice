import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { DEFAULT_WIDGETS_CONFIG } from 'freshservice/constants/widgets-sidebar/changes/details';

module('Integration | Component | module-changes/details/sidebar', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.server.create('change', 1, { id: 1 });
		this.model = await this.store.findRecord('change', 1);
		window.CONNECTOR_APPS_IDS = [448911];
	});

	hooks.afterEach(async function () {
		this.store.unloadAll('change');
		this.owner.destroy('service:store');
	});

	test('Should render default icons by default', async function(assert) {
		await render(hbs`<ModuleChanges::Details::Sidebar @model={{this.model}} @hasStatusPageFeature={{true}} @canViewTimeEntries={{true}}/>`);

			let className;
			DEFAULT_WIDGETS_CONFIG.forEach(({ widgetClass }) => {
				className = widgetClass.split(' ')[0];
				assert.dom(`.${className}`).exists();
			});
	});

	test('Time entries should be hidden if view permission is not there', async function(assert) {
		await render(hbs`<ModuleChanges::Details::Sidebar @model={{this.model}} @canViewTimeEntries={{false}}/>`);

		assert.dom('.change-time-entries-icon').doesNotExist('Time entries is not present');
	});

	test('Maintenance window should be hidden if status maintenance flag is not there', async function(assert) {
		await render(hbs`<ModuleChanges::Details::Sidebar @model={{this.model}} @hasStatusPageFeature={{false}}/>`);

		assert.dom('.change-mw-icon').doesNotExist('Maintenance window is not present');
	});

	test('Should render custom label for maintenance window if it exists', async function(assert) {
		this.defaultFieldsWithCustomLabel = { 'change_window': 'Continuity window' };
		await render(hbs`
			<ModuleChanges::Details::Sidebar
				@model={{this.model}}
				@hasStatusPageFeature={{true}}
				@defaultFieldsWithCustomLabel={{this.defaultFieldsWithCustomLabel}}
			/>
		`);

		assert.dom('.change-mw-icon').hasAttribute('aria-label', 'Continuity window', 'Maintenance window custom label is rendered');
	});

	test('If connector app is installed, dont add it in widget data ', async function (assert) {

		const widgetsSidebarService = this.owner.lookup('service:widgetsSidebar');
		widgetsSidebarService.set('mkpWidgets', [
			{
				id: 448911,
				displayName: 'Workday Connector',
				iconURL: 'https://d3h0owdjgzys62.cloudfront.net/app-assets/8d15a7ae64d01984aea2/app/assets/images/icon.svg',
				location: "ticket_sidebar",
				parentWidgetId: null,
			},
			{
				id: 7388,
				displayName: "Quick View Requester Assets",
				location: "ticket_requester_info",
				iconURL: 'https://d3h0owdjgzys62.cloudfront.net/app-assets/28f086736f25e6848b13/app/icon.svg',
				parentWidgetId: "reqInfoWidget",
			}
		], 'applicationWidgets', ["jira"],
			'selectedWidget', [],
			'widgetsScrollContainer', "widgets-sidebar"
		);
		await render(hbs`
			<ModuleChanges::Details::Sidebar
				@model={{this.model}}
				@hasStatusPageFeature={{true}}
				@defaultFieldsWithCustomLabel={{this.defaultFieldsWithCustomLabel}}
			/>
		`);
		assert.dom('button[aria-label="Quick View Requester Assets"]').exists('Quick View Requester Assets button is rendered');
		assert.dom('button[aria-label="Workday Connector"]').doesNotExist('Workday Connector button is not rendered');
	});
});

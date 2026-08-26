import { module, test } from 'qunit';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import Service from '@ember/service';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';


const MOCK_MODEL = {
	portalName: 'Test Portal',
	updated_at: '2021-10-19T02:38:11+05:30',
	draft: true,
	hasError: false,
	publishAllowed: false,
};

class BuilderServiceStub extends Service {
  currentModel = MOCK_MODEL;
}
const BUILDER_SERVICE_STUB = BuilderServiceStub;

// Customiser tab button (first tab - "Portal custom")
const CUSTOMISER_TAB_SELECTOR = '[data-test-id="details"]';
// Settings tab button (second tab)
const SETTINGS_TAB_SELECTOR = '[aria-controls="portal_settings"]';

module('Integration | Component | portal-designer/topbar-new', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB);
		setProperties(this, {
			model: MOCK_MODEL,
			page: 'home-page-designer',
			activeTab: 'customiser',
			switchTab: (tab) => this.set('activeTab', tab),
		});
	});

	test('when portal-customiser-tab is clicked PortalDesigner is rendered', async function (assert) {
		assert.expect(2);
		setProperties(this, { activeTab: 'settings' });

		await render(hbs`
			<PortalDesigner::TopbarNew
				@model={{this.model}}
				@page={{this.page}}
				@activeTab={{this.activeTab}}
				@switchTab={{this.switchTab}}
				@showTabUI={{true}}
			/>
		`);

		assert.dom('.page-switcher').doesNotExist('PageSwitcher is not rendered when settings tab is active');

		await click(CUSTOMISER_TAB_SELECTOR);

		assert.dom('.page-switcher').exists('PortalDesigner (PageSwitcher) is rendered when portal-customiser-tab is clicked');
	});

	test('when settings tab is clicked PortalDesigner is not rendered', async function (assert) {
		assert.expect(2);
		await render(hbs`
			<PortalDesigner::TopbarNew
				@model={{this.model}}
				@page={{this.page}}
				@activeTab={{this.activeTab}}
				@switchTab={{this.switchTab}}
				@showTabUI={{true}}
			/>
		`);

		assert.dom('.page-switcher').exists('PageSwitcher is rendered when customiser tab is active');

		await click(SETTINGS_TAB_SELECTOR);

		assert.dom('.page-switcher').doesNotExist('PortalDesigner is not rendered when settings tab is clicked');
	});

	test('settings tab contains expected settings link in DOM', async function(assert) {
		assert.expect(2);

		await render(hbs`
			<PortalDesigner::TopbarNew
				@model={{this.model}}
				@page={{this.page}}
				@activeTab={{this.activeTab}}
				@switchTab={{this.switchTab}}
				@showTabUI={{true}}
			/>
		`);

		assert.dom(SETTINGS_TAB_SELECTOR).exists('Settings tab is rendered');
		assert
			.dom(SETTINGS_TAB_SELECTOR)
			.hasAttribute('data-test-settings-link', `/ws/${GLOBAL_WORKSPACE_DISPLAY_ID}/admin/home`);
	});
});

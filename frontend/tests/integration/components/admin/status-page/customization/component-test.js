import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { t } from 'ember-intl/test-support';
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import { TAB_SETTINGS } from 'freshservice/constants/admin/status-page/customization/tabs';
import Customization from 'freshservice/tests/pages/components/admin/status-page/customization';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
};


module('Integration | Component | admin/status-page/customization', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(STUB_ACCOUNT);

		const sinon = getSinonContext();

		const ROUTER_STUB  = {
			currentRoute: {
				name: 'admin.status-pages.show.customization.page-information',
			}
		};

		this.server.create('status-page');
		const statusPages = await this.store.findAll('status-page');
		//eslint-disable-next-line
		const router = this.owner.lookup('router:main');
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();

		setProperties(this, {
			router,
			sinon,
			successFlash : spyFlashMessage('success'),
			dangerFlash : spyFlashMessage('danger'),
			statusPage: statusPages.firstObject
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const renderComponent = async () => {
		await render(hbs`
      <Admin::StatusPage::Customization
				@model={{this.statusPage}}
			/>
    `);
	}

  test('it renders', async function(assert) {
    await renderComponent();
		const tabs = Customization.tabs.tabsList;
		assert.expect(3 + 2 * tabs.length);

		assert.equal(Customization.header.title.text, t('fs.status_page.customization.title'), 'Customization title is rendered');
		assert.equal(Customization.header.description.text, t('fs.status_page.customization.description'), 'Customization description is rendered');
		assert.equal(tabs.length, 5, "5 tabs are rendered");
		tabs.forEach((tab, index) => {
			assert.equal(tab.title.text, t(TAB_SETTINGS[index].title), "tab title is rendered");
			assert.equal(tab.routeName, `#${TAB_SETTINGS[index].name}`, "route name is added");
		});
  });

  test('should be able to switch routes', async function(assert) {
		const router = this.owner.lookup('service:router');
		this.sinon = getSinonContext();
		this.sinon.stub(router, 'transitionTo');
    await renderComponent();
		const tabs = Customization.tabs.tabsList;
		await tabs[1].click();
		const route = 'admin.status-pages.show.customization.email-settings';
		assert.ok(router.transitionTo.calledWithMatch(route), 'tab route is working correctly');
  });
});

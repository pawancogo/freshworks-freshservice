import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { t } from 'ember-intl/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import StatusEmbeds from 'freshservice/tests/pages/components/admin/status-page/embeds';
import { TAB_SETTINGS } from 'freshservice/constants/admin/status-page/embeds/tabs';
import sidebarConfig from 'freshservice/constants/admin/status-page/embeds/side-bar';

const STUB_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1
};

const ROUTER_STUB  = {
	currentRoute: {
		name: 'admin.status-pages.show.embeds.list.badges',
	}
};

module('Integration | Component | admin/status-page/embeds', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentAccount(STUB_ACCOUNT);

		//eslint-disable-next-line
		const router = this.owner.lookup('router:main');
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});

	const renderComponent = async () => {
		await render(hbs`
    	<Admin::StatusPage::Embeds />
    `);
	}

  test('it renders', async function(assert) {
    await renderComponent();
		const tabs = StatusEmbeds.tabs.tabsList;
		assert.expect(3 + 2 * tabs.length);

		assert.equal(StatusEmbeds.header.title.text, t('fs.status_page.status_embeds.title'), 'StatusEmbeds title is rendered');
		assert.equal(StatusEmbeds.header.description.text, t('fs.status_page.status_embeds.description'), 'StatusEmbeds description is rendered');
		assert.equal(tabs.length, TAB_SETTINGS.length, "tabs are rendered");
		tabs.forEach((tab, index) => {
			assert.equal(tab.title.text, t(TAB_SETTINGS[index].title), "tab title is rendered");
			assert.equal(tab.routeName, `#${TAB_SETTINGS[index].name}`, "route name is added");
		});
  });

	test('should be able to switch routes', async function(assert) {
		const sinon = getSinonContext();
		const router = this.owner.lookup('service:router');
		sinon.stub(router, 'transitionTo');
    await renderComponent();
		const tabs = StatusEmbeds.tabs.tabsList;
		await tabs[1].click();
		const route = 'admin.status-pages.show.embeds.list.widgets';
		assert.ok(router.transitionTo.calledWithMatch(route), 'tab route is working correctly');
  });

	test('it renders sidebar', async function (assert) {
		await renderComponent();
		const sidebarSections = StatusEmbeds.sidebar.sidebarSections;

		assert.expect();
		assert.equal(sidebarSections.length, sidebarConfig.length, 'renders all side bar sections successfully');

		sidebarSections.forEach((sidebarSection, index) => {
			const sidebarData = sidebarConfig[index];
			assert.equal(sidebarSection.header.text, sidebarData.title, 'renders sidebar header successfully');
			assert.equal(sidebarSection.descriptions[0].text, sidebarData.description[0].text, 'renders badge description content successfully');
			assert.equal(sidebarSection.descriptions[1].text, sidebarData.description[1].text, 'renders widget description content successfully');
			assert.equal(sidebarSection.link.text, sidebarData.link.name, 'renders link successfully');
			assert.equal(sidebarSection.link.url, sidebarData.link.url, 'link url is rendered successfully');
			assert.ok(sidebarSection.link.icon.isVisible, 'link icon is rendered successfully');
		})
	});

});

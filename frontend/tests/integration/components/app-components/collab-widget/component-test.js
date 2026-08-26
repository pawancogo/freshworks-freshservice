import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { APP_LIST } from 'freshservice/constants/collaboration';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import collabWidget from 'freshservice/tests/pages/components/app-components/collab-widget/collab-widget';
import { aggregatedList } from 'freshservice/mirage/fixtures/slack-collaboration';
import showMoreList from 'freshservice/tests/pages/components/app-components/collab-widget/show-more-list';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import collabList from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/collab-list';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

const mockApiList = [
	{
		key: 'ms_teams',
		title: 'Teams',
		image: 'ms-teams',
	},
	{
		key: 'slack',
		title: 'Slack',
		image: 'slack'
	},
	{
		key: 'zoom',
		title: 'Zoom',
		image: 'zoom'
	},
];

const threadsApi = '/api/_/collaboration/threads';

const testLatestBotAccount = {
	installedApps: {
		msteams: {
			version: 'V4'
		}
	},
	subscription: {
		subscription_plan: 'Enterprise',
	},
	temp_features: []
}

	const STUB_USER = {
		userData: {
			privileged_workspaces: { }
		}
	};

module(
	'Integration | Component | AppComponents | CollabWidget',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.setProperties({ collabChannels : [APP_LIST[1]], activeTabIndex: 0 });
			stubCurrentUser(STUB_USER);
		});

		test('Should render all the tabs and first tab should be active by default',  async function (assert) {
			await render(
				hbs`
				<AppComponents::CollabWidget
				@context="tickets"
				@contextId="10"
				@collabChannels={{this.collabChannels}}
				@activeTabIndex={{this.activeTabIndex}}
			/>`
			);

			assert.equal(collabWidget.collabTabsCount, this.collabChannels.length);

			const firstTabTitle = this.collabChannels[0]?.titleKey ? this.intl.t(this.collabChannels[0]?.titleKey) : this.collabChannels[0]?.title;

			assert.equal(collabWidget.activeTab, firstTabTitle);
		});

		test('Should render all the tabs with icons only(no title) when there more than 2 collab apps',  async function (assert) {
			this.setProperties({ collabChannels : mockApiList, activeTabIndex: 0 })

			await render(
				hbs`<AppComponents::CollabWidget
				@context="tickets"
				@contextId="10"
				@collabChannels={{this.collabChannels}}
				@activeTabIndex={{this.activeTabIndex}}
			/>`
			);
			assert.equal(collabWidget.iconOnlyTabsCount, mockApiList.length);
		});

		test('Should show all the collab channel icons in header when collab widget is collapsed',  async function (assert) {

			await render(
				hbs`
				<AppComponents::CollabWidget
				@context="tickets"
				@contextId="10"
				@collabChannels={{this.collabChannels}}
			/>`
			);

			assert.equal(collabWidget.headerAppIconsCount, 0); // Widget is expanded by default. No app icons should bie shown in widget header

			await collabWidget.clickAccordionHeader();
			assert.equal(collabWidget.headerAppIconsCount, this.collabChannels.length);

			await collabWidget.clickAccordionHeader();
			assert.equal(collabWidget.headerAppIconsCount, 0);
		});

		test('Should show default number of list when collab widget is closed and reopened', async function(assert) {
			this.server.get(threadsApi, aggregatedList, 200);

			this.setProperties({ collabChannels : [APP_LIST[2]] })

			await render(
				hbs`
				<div id='ember-body-content' />
				<AppComponents::CollabWidget
				@context="tickets"
				@contextId="10"
				@collabChannels={{this.collabChannels}}
				@activeTabIndex={{this.activeTabIndex}}
			/>`
			);

			assert.equal(collabList.listCount , 2);
			await showMoreList.clickShowMoreBtn();
			assert.equal(collabList.listCount , aggregatedList.data.items.length);
			await collabWidget.clickAccordionHeader();
			await collabWidget.clickAccordionHeader();
			assert.equal(collabList.listCount , 2);
		})

		test('Should show default number of list when toggle between the tabs', async function(assert) {
			this.setProperties({ collabChannels : [APP_LIST[1], APP_LIST[2]], activeTabIndex: 1 })
			stubCurrentAccount(testLatestBotAccount);
			await render(
				hbs`
				<div id='ember-body-content' />
				<AppComponents::CollabWidget
				@context="tickets"
				@contextId="10"
				@collabChannels={{this.collabChannels}}
				@activeTabIndex={{this.activeTabIndex}}
			/>`
			);
			assert.equal(collabList.listCount , 2);
			await showMoreList.clickShowMoreBtn();
			assert.equal(collabList.listCount , 4);

			await collabWidget.clickSlackTab();
			await collabWidget.clickTeamsTab();
			assert.equal(collabList.listCount , 4);
		})

		test('Should activate correct tab based on parent passed activeTabIndex', async function (assert) {
			this.setProperties({
				collabChannels: [APP_LIST[1], APP_LIST[2]],
				activeTabIndex: 1,
			});
			stubCurrentAccount(testLatestBotAccount);

			await render(hbs`
				<div id='ember-body-content' />
				<AppComponents::CollabWidget
					@context="tickets"
					@contextId="10"
					@collabChannels={{this.collabChannels}}
					@activeTabIndex={{this.activeTabIndex}}
				/>`);
			
			const expectedActiveTabKey = this.collabChannels[1].title;
			assert.strictEqual(
				collabWidget.activeTab, expectedActiveTabKey, `Active tab is '${expectedActiveTabKey}' as expected`
			);
		});
	}
);

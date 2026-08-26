import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { module, test } from 'qunit';
import sams from 'freshservice/mirage/fixtures/sams';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import samList from 'freshservice/tests/pages/components/module-sam/sam-list';

import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

const Slack = sams.find((app) => app.id === 3);
const ChromeConnector = sams.find((app) => app.id === 29930032488);
const ALTO = sams.find((app) => app.id === 29930028874);
const DropBox = sams.find((app) => app.id === 29930028893);
const Alto2 = sams.find((app) => app.id === 29930028875);
const CMDB = sams.find((app) => app.id === 29930028873);

const TEST_MAP = {
	ids: [3, 29930032488, 29930028874, 29930028893, 29930028875, 29930028873],
	badges: {
		SUCCESS: 'ember-badge ember-badge-success',
		IN_PROGRESS: 'ember-badge ember-badge-blue',
		FAILED: 'ember-badge ember-badge-error',
		INCOMPLETE: 'ember-badge ember-badge-error',
	}
}

function getCardString(applicationId) {
	let header_key = null, footer_key = null;
	let header_options = {};

	switch (applicationId) {
		case 3: {
			header_key = 'fs.applications.new_insights.sync_status_header.sync_success';
			footer_key = 'fs.applications.new_insights.sync_status_footer.sync_success_msg';
			header_options.done = 300;
			header_options.leftOver = 0;
			header_options.total = 300;
			break;
		}
		case 29930032488: {
			header_key = 'fs.applications.new_insights.sync_status_header.user_sync_progress';
			footer_key = 'fs.applications.new_insights.sync_status_footer.sync_inprogress_msg_user_data';
			header_options.done = 200;
			header_options.leftOver = 100;
			header_options.total = 300;
			break;
		}
		case 29930028874: {
			header_key = 'fs.applications.new_insights.sync_status_header.usage_sync_progress';
			footer_key = 'fs.applications.new_insights.sync_status_footer.sync_inprogress_msg_usage_data';
			header_options.done = 0;
			header_options.leftOver = 300;
			header_options.total = 300;
			break;
		}
		case 29930028893: {
			header_key = 'fs.applications.new_insights.sync_status_header.sync_failed';
			footer_key = 'fs.applications.new_insights.sync_status_footer.sync_failure_msg';
			header_options.done = 0;
			header_options.leftOver = 300;
			header_options.total = 300;
			break;
		}
		case 29930028875: {
			header_key = 'fs.applications.new_insights.sync_status_header.user_sync_progress_singular';
			footer_key = 'fs.applications.new_insights.sync_status_footer.sync_inprogress_msg_user_data';
			header_options.done = 0;
			header_options.leftOver = 1;
			header_options.total = 1;
			break;
		}
		default:
			return {};
	}

	return {
		header: {
			key: header_key,
			options: header_options,
		},
		footer: {
			key: footer_key,
			options: {
				leftOver: header_options.leftOver,
			}
		}
	}
}

const TEST_VIEW_DETAIL_URLS = {
	3: '/admin/saas_management?status=all_status&integration=slack&config=3#sync_status',
	29930032488: '/admin/saas_management?status=all_status&integration=slack&config=1#sync_status',
	29930028874: '/admin/saas_management?status=all_status&integration=slack&config=2#sync_status',
	29930028893: '/admin/saas_management?status=all_status&integration=slack&config=7#sync_status',
	29930028875: '/admin/saas_management?status=all_status&integration=slack&config=2#sync_status',
}

module('Acceptance | Component | module-sam | list | sync status', function(hooks) {
	setupApplicationTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function() {
		this.store = this.owner.lookup('service:store');
		this.server.create('sam', Slack);

		stubCurrentAccount({
			features: ['saas_app_management', 'saas_app_management_trial'],
			subscription: {
				non_asset_plan: false
			}
		});
		stubCurrentUser(PLAY_GOD_USER);

	});

	hooks.afterEach(async function() {
		this.store.unloadAll('sam');
		this.store.unloadAll('software-status');
		this.owner.destroy('service:store');
		this.owner.destroy('service:currentAccount');
	})

	test('Sync column renders proper status when there is only 1 row', async function(assert) {
		await samList.visitAll();

		assert.equal(samList.tableRows.objectAt(0).statusIcon,
				'status-icon green-circle-tick');
		assert.false(samList.tableRows.objectAt(0).isHoverCardVisible);
		await samList.tableRows.objectAt(0).statusIconMouseEnter();
		assert.true(samList.tableRows.objectAt(0).isHoverCardPresent);
		assert.true(samList.tableRows.objectAt(0).isHoverCardVisible);
		await samList.tableRows.objectAt(0).statusCardMouseLeave();

		const appStatus = this.store.peekRecord('application-sync-status', TEST_MAP.ids[0]);
		const { header, footer } = getCardString(TEST_MAP.ids[0]);
		assert.equal(samList.tableRows.objectAt(0).hoverCard.badgeClass,
				TEST_MAP.badges[appStatus.overallStatus]);
		assert.equal(samList.tableRows.objectAt(0).hoverCard.url,
				TEST_VIEW_DETAIL_URLS[TEST_MAP.ids[0]]);
		assert.equal(samList.tableRows.objectAt(0).hoverCard.body,
				this.intl.t(header.key, header.options));
		assert.equal(samList.tableRows.objectAt(0).hoverCard.footer,
				this.intl.t(footer.key, footer.options));
	})

	test('Sync column renders proper status with proper hover cards', async function(assert) {

		// add 4 more
		this.server.create('sam', ChromeConnector);
		this.server.create('sam', ALTO);
		this.server.create('sam', DropBox);
		this.server.create('sam', Alto2);
		this.server.create('sam', CMDB);

		await samList.visitAll();

		assert.equal(samList.tableRows.objectAt(0).statusIcon, 'status-icon green-circle-tick');
		assert.equal(samList.tableRows.objectAt(1).statusIcon, 'status-icon refresh-combined');
		assert.equal(samList.tableRows.objectAt(2).statusIcon, 'status-icon refresh-combined');
		assert.equal(samList.tableRows.objectAt(3).statusIcon, 'status-icon cross-red');
		assert.equal(samList.tableRows.objectAt(4).statusIcon, 'status-icon refresh-combined');
		assert.equal(samList.tableRows.objectAt(5).statusIcon, 'status-icon grey-icon');

		for(let i=0; i<samList.tableRows.length; i++) {
			assert.false(samList.tableRows.objectAt(i).isHoverCardVisible);
		}

		for(let i=0; i<samList.tableRows.length - 1; i++) {
			await samList.tableRows.objectAt(i).statusIconMouseEnter();
			assert.true(samList.tableRows.objectAt(i).isHoverCardPresent);
			assert.true(samList.tableRows.objectAt(i).isHoverCardVisible)
			await samList.tableRows.objectAt(i).statusCardMouseLeave();
		}

		for(let i=0; i<samList.tableRows.length - 1; i++) {
			const appId = TEST_MAP.ids[i];
			const { header, footer } = getCardString(appId);
			const appStatus = this.store.peekRecord('application-sync-status', appId);
			assert.equal(samList.tableRows.objectAt(i).hoverCard.badgeClass,
					TEST_MAP.badges[appStatus.overallStatus]);
			assert.equal(samList.tableRows.objectAt(i).hoverCard.url, TEST_VIEW_DETAIL_URLS[appId]);
			assert.equal(samList.tableRows.objectAt(i).hoverCard.body,
					this.intl.t(header.key, header.options));
			assert.equal(samList.tableRows.objectAt(i).hoverCard.footer,
					this.intl.t(footer.key, footer.options),
			);
		}

		assert.false(samList.tableRows.objectAt(5).isHoverCardPresent);
	});
});

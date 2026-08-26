import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Service from "@ember/service";
import { sendEvent } from '@ember/object/events';
import serviceList from 'freshservice/tests/pages/components/module-ams/services/list';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { set } from "@ember/object";
import { A } from "@ember/array";
import { t } from 'ember-intl/test-support';

const TEST_USER = {
	privileges: [],
	preferences: { shortcuts_enabled: false }
};

const TEST_ACCOUNT = {
	features: ['service_awareness']
};

const DEFAULT_PARAMS = {
	default_query: undefined,
	order_by: 'created_at',
	order_type: 'desc',
	page: 1,
	per_page: 30,
	query_hash: undefined,
	view: 'all',
};

async function renderComponent() {
	await render(hbs`<ModuleAms::Services::List
			@modelParams = {{this.model.params}}
			@updateIndexPage = {{this.updateIndexPage}}
			@resetViewQueryParams = {{this.resetViewQueryParams}}
			@modelView={{this.model.view}}
		/>`);
}

module('Integration | Component | module-ams/services/list/auto-refresh', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		// eslint-disable-next-line ember/no-classic-classes
		this.owner.register("service:socket-actions-rts", Service.extend({}));

		this.socketsServiceAutoRefresh = this.owner.lookup("service:sockets.alert-auto-refresh-rts");
		set(this.socketsServiceAutoRefresh, 'resetServicesWasCalled', false);
		set(this.socketsServiceAutoRefresh, 'resetAction', function() { this.socketsServiceAutoRefresh.resetServicesWasCalled = true; });
		set(this.socketsServiceAutoRefresh, 'initializeRTSConnection', () => {});
		set(this.socketsServiceAutoRefresh, 'closeRTSConnection', () => {});



		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('workspaces', 'asset-types', 'services');

		this.servicesServices = this.owner.lookup('service:services');

		this.socket = this.owner.lookup('service:sockets.service-auto-refresh-rts');

		set(this, "onAutoRefreshReload", sinon.stub());

		const defaultFilterView = await this.store.peekRecord('services-filter', 'all');
		this.setProperties({
			model: { view: defaultFilterView, params: DEFAULT_PARAMS },
			updateIndexPage: sinon.stub(),
			resetViewQueryParams: sinon.stub()
		});
		// eslint-disable-next-line ember/no-private-routing-service
		this.router = this.owner.lookup('router:main');

		this.router.currentRoute = {
			queryParams: {
				per_page: 30
			}
		};
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy('service:services');
	});

	test('it should render auto refresh notification', async function (assert) {
		let EXPECTED_TEXT = `1 ${t('fs.services.auto_refresh.operational.singular')} 2 ${t('fs.services.auto_refresh.need_attention.plural')}`;

		await renderComponent();

		set(this.socket, 'updateServicesToOperational', A(['Test Service']));
		set(this.socket, 'updatedServicesToNeedsAttention', A(['Test Needs Attention Service', '2']));
		sendEvent(this.socket, 'service_health_update');

		await settled();

		assert.equal(
			serviceList.notifications.autoRefresh.text.toLowerCase(),
			EXPECTED_TEXT.toLowerCase(),
			'Service notification appears as expected'
		);
	});

	test('it should refresh route on clicking auto refresh notification', async function (assert) {
		const routerTransitionToStub = sinon.stub();
		this.router.transitionTo = routerTransitionToStub;

		await renderComponent();

		set(this.socket, 'updateServicesToOperational', A(['Test Service']));

		await settled();
		await serviceList.notifications.autoRefresh.click();
		assert.ok(routerTransitionToStub.calledWith('dashboard.index'), 'Called with dashboard index');
	});
});

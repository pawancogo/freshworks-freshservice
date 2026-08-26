import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import ENV from 'freshservice/config/environment';
import { VISIBILITY_VALUE } from 'freshservice/constants/dashboard/fields';
import { MIN_LIST_FOR_SEARCH } from 'freshservice/constants/dashboard/list';
import DASHBOARD_FIXTURES from 'freshservice/mirage/fixtures/dashboards';
import HeaderPage from 'freshservice/tests/pages/components/module-dashboard/header';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';

const MOCK_DATA = {
	dashboardIds: [1000004107, 1000008006, 1000008007, 1000009999, 100078999, 10000045654],
};

const DASHBOARD_LIMIT = 20;

const TEST_USER = {
	privileges: ['manage_team_dashboards'],
	userData: {
		privileged_workspaces: { 
			manage_team_dashboards: [1]}
	}
};
const TEST_ACCOUNT = {
	features: ["team_dashboard"],
	isSingleWsMode: true
};

async function renderComponent(thisRef, properties = {}) {
	const dashboardList = await thisRef.store.findAll('dashboard');
	const dashboardId = properties.dashboardId || MOCK_DATA.dashboardIds[2];
	const currentDashboard = properties.dashboard || await thisRef.store.findRecord('dashboard', dashboardId, {
		includeId: dashboardId !== 'default',
		adapterOptions: {
			defaultDashboard: dashboardId === 'default',
		}
	});
	await thisRef.store.pushPayload({ 'workspaces': [...workspaceListData.workspaces] });

	setProperties(thisRef, {
		dashboardList: dashboardList,
		currentDashboard: currentDashboard,
	});
	await render(hbs`
		<ModuleDashboard::Header
			@model={{this.currentDashboard}}
			@dashboardList={{this.dashboardList}}
		/>
	`);
}

module('Integration | Component | module-dashboard | header', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		setProperties(this, {
			store: this.owner.lookup('service:store'),
			router: this.owner.lookup('service:router'),
			sinon: getSinonContext(),
			currentUser: this.owner.lookup('service:current-user'),
		});

		this.server.loadFixtures('dashboards');
		this.server.loadFixtures('dashboard-details');
		this.owner.setupRouter();
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render header with proper elements', async function (assert) {
		await renderComponent(this);

		assert.ok(HeaderPage.isMenuTriggerVisible, "Menu trigger was visible");
		assert.equal(HeaderPage.menuTriggerText, this.currentDashboard.name, "Current dashboard name should match");
		assert.ok(HeaderPage.isDashboardDropdownVisible, "Dashboard dropdown was visible");
	});

	test('Should render dropdown with proper options', async function (assert) {
		await renderComponent(this);

		await HeaderPage.openDashboardDropdown();

		const EXPECTED_DROPDOWN_OPTIONS = ['fs.common.edit', 'fs.common.clone', 'fs.common.delete'].map((i) => this.intl.t(i));
		const renderedDropdownOptions = HeaderPage.dashboardDropdownOptions.map((elem) => elem.text.trim());
		assert.deepEqual(renderedDropdownOptions, EXPECTED_DROPDOWN_OPTIONS, "Dropdown options should match");
	});

	test('Should not show delete button for default dashboard', async function (assert) {
		await renderComponent(this, { dashboardId: 'default' });

		await HeaderPage.openDashboardDropdown();

		const isDeleteButtonVisible = HeaderPage.dashboardDropdownOptions.toArray().includes(this.intl.t('fs.common.delete'));
		assert.notOk(isDeleteButtonVisible, "Delete button was not shown");
	});

	test('Should show dashboard list properly', async function (assert) {
		await renderComponent(this);

		await HeaderPage.openSidebar();

		assert.equal(
			HeaderPage.dashboardList.length,
			DASHBOARD_FIXTURES.length,
			"Dashboard length should match",
		);
		const EXPECTED_DASHBOARD_NAMES = DASHBOARD_FIXTURES.map((elem) => elem.name);
		const renderedDashboardNames = HeaderPage.dashboardList.map((elem) => elem.text.trim());
		assert.deepEqual(
			EXPECTED_DASHBOARD_NAMES,
			renderedDashboardNames,
			"Dashboard names should match",
		)
	});

	test('Should render proper links on dashboard', async function (assert) {
		await renderComponent(this);

		await HeaderPage.openDashboardDropdown();
		assert.equal(
			HeaderPage.editDashboardLink.split(ENV.rootURL)[1],
			`dashboard/${this.currentDashboard.id}/edit`,
			"Edit dashboard link should match",
		);

		await HeaderPage.openSidebar();
		assert.equal(
			HeaderPage.newDashboardLink.split(ENV.rootURL)[1],
			`dashboard/new`,
			"New dashboard link should match",
		);

		assert.equal(
			HeaderPage.dashboardList[0].link.split(ENV.rootURL)[1],
			`dashboard/default`,
			"Default dashboard link should match",
		);

		assert.equal(
			HeaderPage.dashboardList[1].link.split(ENV.rootURL)[1],
			`dashboard/${DASHBOARD_FIXTURES[1].id}`,
			"Non default dashboard link should match",
		);
	});

	test('Should render delete dashboard confirmation modal', async function (assert) {
		await renderComponent(this);

		await HeaderPage.openDashboardDropdown();
		await HeaderPage.clickDeleteDashboard();

		assert.equal(
			HeaderPage.deleteDashboardModal.title,
			`${this.intl.t('fs.common.delete')} ${this.currentDashboard.name}?`,
			"Modal title should match",
		);
		assert.equal(
			HeaderPage.deleteDashboardModal.body,
			this.intl.t('fs.dashboard.team_dashboard.confirm_delete'),
			"Modal body should match",
		);
	});

	test('Should delete a dashboard successfully', async function (assert) {
		this.sinon.stub(this.router, 'transitionTo');
		const successFlash = spyFlashMessage('success');
		await renderComponent(this);

		await HeaderPage.openDashboardDropdown();
		await HeaderPage.clickDeleteDashboard();
		await HeaderPage.deleteDashboardModal.confirm();

		assert.deepEqual(
			this.router.transitionTo.getCall(0).args,
			['dashboard.show', 'default'],
			"Should call transitionTo with proper arguments"
		);

		assert.ok(
			successFlash.calledOnceWithExactly(
				this.intl.t('fs.dashboard.success.delete', { dashboard_name: this.currentDashboard.name })
			),
			"Success flash was called once with proper message",
		);
	});

	test('Should display error flash if delete api fails', async function (assert) {
		this.server.delete('/api/_/dashboards/:id', {}, 500);
		const errorFlash = spyFlashMessage('danger');
		await renderComponent(this);

		await HeaderPage.openDashboardDropdown();
		await HeaderPage.clickDeleteDashboard();
		await HeaderPage.deleteDashboardModal.confirm();

		assert.ok(
			errorFlash.calledOnceWithExactly(
				this.intl.t('fs.dashboard.errors.delete', { dashboard_name: this.currentDashboard.name })
			),
			"Error flash was called once with proper message",
		);
	});

	test('Should clone a dashboard successfully', async function (assert) {
		this.sinon.stub(this.router, 'transitionTo');
		const successFlash = spyFlashMessage('success');
		const cloneId = new Date().getTime();
		const mockRequest = this.sinon.fake(() => ({
			dashboard: { id: cloneId },
		}));
		this.server.post('/api/_/dashboards/:id/clone', mockRequest);
		await renderComponent(this);

		await HeaderPage.openDashboardDropdown();
		await HeaderPage.clickCloneDashboard();

		const EXPECTED_REQUEST_BODY = {
			name: `${this.intl.t('fs.common.copy_of')} ${this.currentDashboard.name}`,
			visibility: { visibility: parseInt(VISIBILITY_VALUE.ONLY_ME) }
		};
		assert.deepEqual(
			mockRequest.lastArg.requestBody,
			JSON.stringify(EXPECTED_REQUEST_BODY),
			"Clone api request body should match",
		);
		assert.deepEqual(
			this.router.transitionTo.getCall(0).args,
			['dashboard.edit', cloneId],
			"Should call transitionTo with proper arguments"
		);
		assert.ok(
			successFlash.calledOnceWithExactly(
				this.intl.t('fs.dashboard.success.clone', { dashboard_name: this.currentDashboard.name })
			),
			"Success flash was called once with proper message",
		);
	});

	test('Should display error flash if clone api fails', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		this.server.delete('/api/_/dashboards/:id/clone', {}, 500);
		await renderComponent(this);

		await HeaderPage.openDashboardDropdown();
		await HeaderPage.clickCloneDashboard();

		assert.ok(
			errorFlash.calledOnceWithExactly(
				this.intl.t('fs.dashboard.errors.clone', { dashboard_name: this.currentDashboard.name })
			),
			"Error flash was called once with proper message",
		);
	});

	test('should enable searching if dashboard count is greater than or equal to `MIN_LIST_FOR_SEARCH`', async function (assert) {
		const defaultDashboard = this.server.db.dashboards.findBy({ is_shared: false });
		const dashboardName = "Rest Dashboards";
		this.server.db.dashboards.remove();
		this.server.createList('dashboard', 1, defaultDashboard);
		this.server.createList('dashboard', MIN_LIST_FOR_SEARCH - 1, { ...DASHBOARD_FIXTURES[0], id: undefined, is_shared: true, name: dashboardName });

		await renderComponent(this, { dashboardId: 'default' });
		await HeaderPage.openSidebar();

		await HeaderPage.filSearchbar(defaultDashboard.name);
		await HeaderPage.triggerSearch();
		assert.equal(HeaderPage.dashboardList.length, 1, "dashboard count should be 1");

		await HeaderPage.filSearchbar(dashboardName);
		await HeaderPage.triggerSearch();
		assert.equal(HeaderPage.dashboardList.length, MIN_LIST_FOR_SEARCH - 1, `dashboard count should be ${MIN_LIST_FOR_SEARCH - 1}`);

		// reset dashboard list on clear search
		await HeaderPage.filSearchbar('');
		await HeaderPage.triggerSearch();
		assert.equal(HeaderPage.dashboardList.length, MIN_LIST_FOR_SEARCH, `dashboard count should be ${MIN_LIST_FOR_SEARCH} on clear search`);

		// reset dashboard list on close sidebar
		await HeaderPage.filSearchbar(defaultDashboard.name);
		await HeaderPage.triggerSearch();
		await HeaderPage.closeSidebar()
		await HeaderPage.openSidebar();
		assert.equal(HeaderPage.dashboardList.length, MIN_LIST_FOR_SEARCH, `dashboard count should be ${MIN_LIST_FOR_SEARCH} on sidebar toggle`);
	});

	test('Should disable new button if dashboard limit is reached', async function (assert) {
		this.server.createList('dashboard', DASHBOARD_LIMIT,
			{ ...DASHBOARD_FIXTURES[0], id: undefined, is_shared: true, user_id: this.currentUser.userId }
		);

		await renderComponent(this, { dashboardId: 'default' });

		await HeaderPage.openSidebar();
		assert.ok(HeaderPage.isNewDashboardBtnDisabled, "New dashboard button was disabled");
		assert.equal(
			HeaderPage.dashboardLimitInfo,
			this.intl.t('fs.dashboard.team_dashboard.dashboard_limit.limit_reached'),
			"Dashboard limit reached message should be displayed",
		);
	});

	test('Should hide new button if manage team dashboard previlege is not available', async function (assert) {
		
		const TEST_USER1 = {
			privileges: [],
			isBusinessAgent: false,
		};

		stubCurrentUser(TEST_USER1);

		await renderComponent(this, {dashboardId: MOCK_DATA.dashboardIds[3]});		
		await HeaderPage.openSidebar();
		assert.notOk(HeaderPage.isNewDashboardButtonVisible, "New Dashboard button is not visible");	
	});

	test('Should render dropdown with proper options with ESM Dashboard Enhancements', async function (assert) {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		await renderComponent(this, {dashboardId: MOCK_DATA.dashboardIds[3]});		
		await HeaderPage.openDashboardDropdown();
		const EXPECTED_DROPDOWN_OPTIONS = ['fs.common.edit', 'fs.common.clone', 'fs.common.delete'].map((i) => this.intl.t(i));
		const renderedDropdownOptions = HeaderPage.dashboardDropdownOptions.map((elem) => elem.text.trim());
		assert.deepEqual(renderedDropdownOptions, EXPECTED_DROPDOWN_OPTIONS, "Dropdown options should match");
	});

	test('Business agents should not be allowed to edit/ delete or clone dashboards in Single Workspace mode', async function (assert) {
	
		const TEST_USER1 = {
			privileges: ['manage_team_dashboards'],
			isBusinessAgent: true,
		};
		stubCurrentUser(TEST_USER1);
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent(this, {dashboardId: MOCK_DATA.dashboardIds[3]});		

		assert.notOk(HeaderPage.isDashboardDropdownVisible, "Dashboard dropdown was not visible");
	});

	test('Business agents should be allowed to edit, delete dashboards if the dashboard has group only visibility in not IT workspace', async function (assert) {
		const TEST_USER1 = {
			privileges: ['manage_team_dashboards'],
			isBusinessAgent: true,
			userData: {
				privileged_workspaces: {
					manage_team_dashboards: [8]
				}
			}
		};
		let multiWsAccount = TEST_ACCOUNT
		multiWsAccount.isSingleWsMode = false;
		multiWsAccount.isMultiWorkspaceMode = true;
		stubCurrentAccount(multiWsAccount);
		stubCurrentUser(TEST_USER1);
		await this.store.pushPayload({'group': {id: 4, name: 'Test Group', workspace_id: 8}})
		await renderComponent(this, {dashboardId: MOCK_DATA.dashboardIds[4]});

		await HeaderPage.openDashboardDropdown();
		const EXPECTED_DROPDOWN_OPTIONS = ['fs.common.edit', 'fs.common.delete'].map((i) => this.intl.t(i));
		const renderedDropdownOptions = HeaderPage.dashboardDropdownOptions.map((elem) => elem.text.trim());
		assert.deepEqual(renderedDropdownOptions, EXPECTED_DROPDOWN_OPTIONS, "Dropdown options should match");
	});

	test('Business agent should not be allowed to edit, delete dashboards if the dashboard has group only visibility but the group is in IT workspace', async function (assert) {
		const TEST_USER1 = {
			privileges: ['manage_team_dashboards'],
			isBusinessAgent: true,
			userData: {
				privileged_workspaces: {
					manage_team_dashboards: [8]
				}
			}
		};
		let multiWsAccount = TEST_ACCOUNT
		multiWsAccount.isSingleWsMode = false;
		multiWsAccount.isMultiWorkspaceMode = true;
		stubCurrentAccount(multiWsAccount);
		stubCurrentUser(TEST_USER1);
		await this.store.pushPayload({'group': {id: 4, name: 'Test Group', workspace_id: 23}})
		let currentDashboard = await this.store.findRecord('dashboard', MOCK_DATA.dashboardIds[4]);
		await renderComponent(this, {dashboardId: MOCK_DATA.dashboardIds[4], dashboard: currentDashboard});
		assert.notOk(HeaderPage.isDashboardDropdownVisible, "Dashboard dropdown was not visible");
	});

	test("Business agent can't create a new dashboard within a single workspace account (IT workspace), even if they have the manage team dashboards privilege.", async function (assert) {
  
  const TEST_USER1 = {
   privileges: ['manage_team_dashboards'],
   isBusinessAgent: true,
   userData: {
    privileged_workspaces: { 
     manage_team_dashboards: [1]}
   }
  };

  stubCurrentUser(TEST_USER1);
  await renderComponent(this, {dashboardId: MOCK_DATA.dashboardIds[3]});  
  await HeaderPage.openSidebar();
  assert.notOk(HeaderPage.isNewDashboardButtonVisible, "New Dashboard button is not visible"); 
 });

	test("IT agents can edit dashboard in multi workspace account, if they have the manage team dashboards privilege.", async function (assert) {
  
  const TEST_USER1 = {
   privileges: ['manage_team_dashboards'],
   isBusinessAgent: false,
   userData: {
    privileged_workspaces: { 
     manage_team_dashboards: [1]}
   }
  };

		const TEST_ACCOUNT1 = {
			features: ["team_dashboard"],
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		};

  stubCurrentUser(TEST_USER1);
		stubCurrentAccount(TEST_ACCOUNT1);
  await renderComponent(this, {dashboardId: MOCK_DATA.dashboardIds[3]});  
		assert.ok(HeaderPage.isDashboardDropdownVisible, "Dashboard dropdown was visible");
 });


	test("IT agents cannot edit/ delete dashboard in multi workspace account, if they do not have manage team dashboards privilege in workspace with which dashboard group is associated.", async function (assert) {
  
  const TEST_USER1 = {
   privileges: ['manage_team_dashboards'],
   isBusinessAgent: false,
   userData: {
    privileged_workspaces: { 
     manage_team_dashboards: [1]}
   }
  };

		const TEST_ACCOUNT1 = {
			features: ["team_dashboard"],
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		};

  stubCurrentUser(TEST_USER1);
		stubCurrentAccount(TEST_ACCOUNT1);
  await renderComponent(this, {dashboardId: MOCK_DATA.dashboardIds[4]});  
		await HeaderPage.openDashboardDropdown();
		const EXPECTED_DROPDOWN_OPTIONS = [ 'fs.common.clone'].map((i) => this.intl.t(i));
		const renderedDropdownOptions = HeaderPage.dashboardDropdownOptions.map((elem) => elem.text.trim());
		assert.deepEqual(renderedDropdownOptions, EXPECTED_DROPDOWN_OPTIONS, "Dropdown options should match");

 });
	test("Business agents should not be allowed to edit/ delete IT Workspace in multi workspace mode.", async function (assert) {
  
  const TEST_USER1 = {
   privileges: ['manage_team_dashboards'],
   isBusinessAgent: true,
   userData: {
    privileged_workspaces: { 
     manage_team_dashboards: [1]}
   }
  };

		const TEST_ACCOUNT1 = {
			features: ["team_dashboard"],
			isMultiWorkspaceMode: true,
			isSingleWsMode: false
		};

		stubCurrentAccount(TEST_ACCOUNT1);
  stubCurrentUser(TEST_USER1);
		let dashboardId = MOCK_DATA.dashboardIds[5];
		let currentDashboard = await this.store.findRecord('dashboard', dashboardId);
		await renderComponent(this, {dashboardId: MOCK_DATA.dashboardIds[5], dashboard: currentDashboard.serialize()});
		assert.notOk(HeaderPage.isDashboardDropdownVisible, "Dashboard dropdown was not visible");
 })
});

import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import hbs from 'htmlbars-inline-precompile';

// pages
import usersTab from 'freshservice/tests/pages/components/module-sam/sam-users';
import userListFilter from "freshservice/tests/pages/components/module-sam/user-list-filter";

// fixtures
import sams from 'freshservice/mirage/fixtures/sams';
import appUsers from 'freshservice/mirage/fixtures/application-users';
import licenses from 'freshservice/mirage/fixtures/application-licenses';
import users from 'freshservice/mirage/fixtures/users';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

// Freshservice details from sams fixture is used here
let FRESHSERVICE = sams.find((app) => app.id === 2);
let AARON = appUsers.find((inst) => inst.id === 1);
let PETRA = appUsers.find((inst) => inst.id === 2);
let AARON_USER_REF = users.find((inst) => inst.id === 1);
let EARLIER_DATE = '16 Jun, 2020';
let LATER_DATE = '19 Jun, 2020';
let FRESHWORKS_LICENSE = licenses.find((inst) => inst.id === 2);
let PAGE_INFO_SECOND = 'Showing 21 to 22 of 22';
let PAGE_INFO_FIRST = 'Showing 1 to 20 of 22';
const ROUTER_STUB = {
	queryParams: {
		id: 12,
		page: 1,
		order_type: 'desc',
		order_by: 'name'
	}
};

const TEST_USER_WITH_PRIV = {
	privileges: ["manage_ci" , "view_ci", "export_ci"]
};

const TEST_USER_WITHOUT_PRIV = {
	privileges: ["view_manage"]
};

const TEST_ACCOUNT_WITH_SORTING_FEATURE = {
	temp_features: ["sf_user_search_enhancement"]

}

const TEST_ACCOUNT = {
	temp_features: ["sf_user_search_enhancement"]
};

const renderComponent = async () => {
	await render(hbs`<ModuleSam::Details::Users
		@model		 = {{this.model}}
		@userListRes = {{this.userListRes}}
		@showLicensesTab = {{this.showLicensesTab}}
		@refreshSummary = {{this.refreshSummary}}
		@refreshUsers	=	{{this.refreshUsers}}
		@routeToUserWithParams = {{this.routeToUserWithParams}}
		@toggleSidebar		=	{{this.toggleSidebar}}
		@isSidebarEnabled	=	{{this.isSidebarEnabled}}
		@fetchedUserData	=	{{true}}
	/>`);
}


module('Integration | Component | module-sam | details | userslistPage', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks, {
		fs: {
			common: {
				paginate_showing_x_to_y_of_z: 'Showing {start} to {end} of {total}',
				all: 'All'
			},
			applications: {
				list: {
					status_map: {
						low_usage_users: 'low_usage_users'
					}
				}
			}
		}
	});
	setupSinonSandbox(hooks);

	let sinon;

	hooks.beforeEach(async function() {
		stubCurrentUser(TEST_USER_WITH_PRIV);
		stubCurrentAccount(TEST_ACCOUNT);
		sinon = getSinonContext();
		this.server.create('application-user', 2);

		let store = this.owner.lookup('service:store');
		let storeRecord = store.createRecord('sam', FRESHSERVICE);
		let model = {
			sam: storeRecord
		};
		let router = this.owner.lookup("router:main");
		store.pushPayload({ 'application-user': appUsers });
		const userListRes = store.peekAll('application-user');

		// mock router
		router.currentRoute = ROUTER_STUB;
		router.setupRouter();
		
		// mock userListResponse
		userListRes.meta = {
			count: userListRes.length,
			usage_columns: {
				column_1: { data_type: 'df_string_array_01', choices: ['Basic', 'Licensed', 'On-Prem'] }
			}
		};
		this.setProperties({
			model,
			userListRes,
			routeToUserWithParams: sinon.stub(),
			refreshUsers: sinon.stub()
		});
	});
	
	hooks.afterEach(async function() {
		const store = this.owner.lookup('service:store');
		store.unloadAll('application-user');
		this.owner.destroy('service:store');
		this.owner.destroy('service:router');
		this.owner.destroy('service:currentUser');
	});

	// to be changed after Ember Table Migration from LightTableWrapper to EmberTableWrapper
	skip('clicking on the assigned date header should sort the table based on the license assigned date', async function(assert) {
		// Arrange
		this.server.loadFixtures('applicationUsers');

		// Act
		await render(hbs`<ModuleSam::Details::Users
			@model = {{model}}
		/>`);

		await usersTab.sortByAssignedDate();
		// Assert - name sorted in desc order
		assert.equal(usersTab.tableRows.objectAt(0).assignedDate, LATER_DATE);

		await usersTab.sortByAssignedDate();
		// Assert - aname sorted in asc order
		assert.equal(usersTab.tableRows.objectAt(0).assignedDate, EARLIER_DATE);

	});

	test('next and prev button in the pagination should render respective pages', async function(assert) {
		// Arrange
		// this.server.loadFixtures('applicationUsers');
		stubCurrentAccount({
			features: ['saas_app_management', 'saas_app_management_trial'],
		});
		// Act
		await renderComponent();

		await usersTab.navigateToNext();
		// Assert
		assert.equal(usersTab.pageInfo, PAGE_INFO_SECOND);

		await usersTab.navigateToPrev();

		// Assert
		assert.equal(usersTab.pageInfo, PAGE_INFO_FIRST);

	});

	test('adding a user should show success message ,list the user in the table and refresh summary page', async function(assert) {
		// Arrange
		this.server.create('applicationLicense', FRESHWORKS_LICENSE);
		this.server.create('user', AARON_USER_REF);

		let spy = sinon.spy(),
			refreshUsersSpy = sinon.spy(),
			successFlashSpy = spyFlashMessage();

		this.setProperties({
			showLicensesTab: true,
			refreshSummary: spy,
			refreshUsers: refreshUsersSpy,
		});

		// Act
		await renderComponent();

		await usersTab.addUser();
		await usersTab.formUtils.autocompleteSelectMultiple('userId', AARON_USER_REF.name, 1);
		await usersTab.formUtils.autocompleteSelectMultiple('licenseId', FRESHWORKS_LICENSE.name, 1);
		await usersTab.confirmSubmit();

		// Assert
		assert.ok(await successFlashSpy.calledOnce);
		assert.ok(await spy.calledOnce);
		assert.ok(refreshUsersSpy.calledOnce);
		assert.equal(usersTab.tableRows.objectAt(0).name, AARON_USER_REF.name);
		assert.equal(usersTab.tableRows.objectAt(0).license, FRESHWORKS_LICENSE.name);

	});

	test('allocating a license should show success message ,list the license in the table and refresh summary page', async function(assert) {
		// Arrange
		this.server.create('applicationLicense', FRESHWORKS_LICENSE);
		this.server.create('applicationUser', AARON);

		let successFlashSpy = spyFlashMessage();

		this.set('showLicensesTab', true);

		// Act
		await renderComponent();

		await usersTab.selectRows()
			.allocateLicense();

		await usersTab.formUtils.autocompleteSelectMultiple('licenseId', FRESHWORKS_LICENSE.name, 1);
		await usersTab.confirmSubmit();

		// Assert
		assert.ok(await successFlashSpy.calledOnce);
		assert.equal(usersTab.tableRows.objectAt(0).license, FRESHWORKS_LICENSE.name);

	});

	test('deallocating a license should show success message ,remove the license in the table and refresh summary page', async function(assert) {
		// Arrange
		this.server.create('applicationLicense', FRESHWORKS_LICENSE);
		this.server.create('applicationUser', AARON);

		let successFlashSpy = spyFlashMessage();

		this.set('showLicensesTab', true);

		await renderComponent();

		await usersTab.selectRows()
			.deAllocateLicense()
			.confirmSubmit();

		// Assert
		assert.ok(await successFlashSpy.calledOnce);
	});

	test('adding an existing user should throw error message', async function(assert) {
		// Arrange
		let errorFlashSpy = spyFlashMessage('danger'),
			spy = sinon.spy();
		this.server.create('applicationLicense', FRESHWORKS_LICENSE);

		// Mocking the api to throw error
		this.server.post('api/_/applications/:id/users', () => {
			return {
				application_users: [{
					errors: [{
						message: 'User already present',
						code: 'application_user_present'
					}]
				}]
			};

		}, 500);

		// Act
		this.setProperties({
			showLicensesTab: true,
			refreshSummary: spy
		});
		await renderComponent();

		await usersTab.addUser();
		await usersTab.formUtils.autocompleteSelectMultiple('userId', AARON_USER_REF.name, 1);
		await usersTab.formUtils.autocompleteSelectMultiple('licenseId', FRESHWORKS_LICENSE.name, 1);
		await usersTab.confirmSubmit();

		// Assert
		assert.ok(await errorFlashSpy.calledOnce);

	});

	test('deleting a user should show success or error message if api throws error', async function(assert) {
		// Arrange
		let successFlashSpy = spyFlashMessage(),
			refreshSummarySpy = sinon.spy(),
			errorFlashSpy = spyFlashMessage('danger');

		this.set('refreshSummary', refreshSummarySpy);

		// Act
		await renderComponent();

		await usersTab.selectRows()
			.deleteUsers()
			.confirmSubmit();

		this.server.delete('/api/_/applications/:id/users', () => {

			return {
				errors: [{
					message: 'Installation cannot be deleted'
				}]
			};

		}, 500);

		await usersTab
			.deleteUsers()
			.confirmSubmit();

		// Assert
		assert.ok(refreshSummarySpy.calledOnce, 'Refresh summary is called once on success');
		assert.ok(await errorFlashSpy.calledOnce, 'Error flash message is displayed on API error');
		assert.ok(await successFlashSpy.calledOnce, 'Success flash message is displayed on successfull delete');
	});

	test('clicking on the select all button should select all the rows', async function(assert) {
		// Arrange
		this.server.create('applicationUser', AARON);
		this.server.create('applicationUser', PETRA);

		// Act
		await renderComponent();

		await usersTab.selectAll();

		// Assert
		usersTab.tableRows.forEach(function(row) {
			assert.ok(row.isSelected);
		});
	});

	test('clicking on close of add user modal should clear the selected values', async function(assert) {
		// Arrange
		this.server.create('applicationLicense', FRESHWORKS_LICENSE);
		this.server.create('user', AARON_USER_REF);

		// Act
		this.set('showLicensesTab', true);
		await renderComponent();

		await usersTab.addUser();
		await usersTab.formUtils.autocompleteSelectMultiple('userId', AARON_USER_REF.name, 1);
		await usersTab.formUtils.autocompleteSelectMultiple('licenseId', FRESHWORKS_LICENSE.name, 1);
		await usersTab.closeModal()
			.addUser();

		// Assert
		let name = await usersTab.formUtils.getDataForField('userId', true);
		let license = await usersTab.formUtils.getDataForField('licenseId', true);

		assert.notOk(name.selected);
		assert.notOk(license.selected);
	});


	test('search should be visible only for all users view', async function(assert) {
		await renderComponent();
		assert.ok(usersTab.search.visible, 'Search should be visible');
		await usersTab.formUtils.selectBasicDropdown('update-user-views', 'low_usage_users');
		assert.notOk(usersTab.search.visible, 'Search should not be visible');
	});

	test('should toggle filter when search is applied and search should be reset when filter applied', async function(assert) {
		this.set('toggleSidebar', (val) => {
			this.set('isSidebarEnabled', val ? val : !this.get('isSidebarEnabled'));
		});
		await renderComponent();
		await usersTab.openFilterPane();
		await assert.ok(usersTab.isFilterVisible, 'Filter should be visible');
		
		// serach for user, filter should be toggled
		await usersTab.search.fill('sample user');
		await usersTab.search.trigger({code: 'Enter', which: 13});
		await assert.notOk(usersTab.isFilterVisible, 'Filter should be not visible');
		
		// clear search 
		await usersTab.search.fill('');
		await usersTab.search.trigger({code: 'Enter', which: 13});
		await assert.ok(usersTab.isFilterVisible, 'Filter should be visible');

		// search for user and apply filter, search should be cleared
		await usersTab.search.fill('sample user');
		await usersTab.search.trigger({code: 'Enter', which: 13});
		await usersTab.openFilterPane();
		await userListFilter.clickFilterApply();
		assert.equal(usersTab.search.text, '', 'Search value is cleared');
	});

	test('should not display add user button without manage_ci privilege', async function(assert) {
		stubCurrentUser(TEST_USER_WITHOUT_PRIV);
		await renderComponent();
		assert.notOk(usersTab.isAddUserBtnVisible, 'Add user button is not visible');
	});

	test('clicking on the user name header should sort the table based on user name', async function(assert) {
		stubCurrentUser(TEST_USER_WITH_PRIV);
		stubCurrentAccount(TEST_ACCOUNT_WITH_SORTING_FEATURE);
		// Arrange
		this.server.create('applicationUser', AARON);
		this.server.create('applicationUser', PETRA);


		// Act
		await renderComponent();
		assert.ok(usersTab.isUserNameOrderDescending, 'Default user name has descending order.');

		//trigger sorting by user name
		await usersTab.sortByName();
		assert.ok(usersTab.isUserNameOrderAscending, 'user name order has changed to ascending.');

	});

	test('it has export button when temp feature and export privilege is present', async function(assert) {
		stubCurrentUser(TEST_USER_WITH_PRIV);
		stubCurrentAccount(TEST_ACCOUNT);
		// Arrange
		this.server.create('applicationUser', AARON);

		await renderComponent();
	    assert.ok(usersTab.isExportVisible, 'Export button is visible');

	});

	test('it has export button when no temp feature and view privilege is present', async function(assert) {
		stubCurrentUser(TEST_USER_WITH_PRIV);
		stubCurrentAccount(TEST_ACCOUNT_WITH_SORTING_FEATURE);
		// Arrange
		this.server.create('applicationUser', AARON);

		await renderComponent();
	    assert.ok(usersTab.isExportVisible, 'Export button is visible');

	});
});

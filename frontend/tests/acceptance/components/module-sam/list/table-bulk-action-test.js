import { module, test } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import samList from 'freshservice/tests/pages/components/module-sam/sam-list';
import sams from 'freshservice/mirage/fixtures/sams';
import samsFailure from 'freshservice/mirage/fixtures/sams-failure';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

const STATUSDD = {
	managed: 'Managed',
	ignored: 'Ignored',
	restricted: 'fs.applications.list.status_map.restricted'
};

const ADRESS_BOOK_MANAGER = sams.find((app) => app.id === 1);

const SOFTWARENAME = 'AddressBookManager';
const CATEGORYNAME = 'accounts';
const CATEGORYNAMENEW = 'accounts new';

// module('Acceptance | Component | module-sam | list | bulk-action', function(hooks) {
module('Acceptance | Component | module-sam | list | bulk-action', function(hooks) {
	setupApplicationTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);


	hooks.beforeEach(async function() {
		stubCurrentUser(PLAY_GOD_USER);
		stubCurrentAccount({
			subscription: {
				subscription_plan: "Enterprise"
			},
			isSingleWsMode: false,
			currentWorkspaceId: 1
		});
		this.server.create('sam', ADRESS_BOOK_MANAGER);
	});

	test('Changing status of a software should reflect in the table properly', async function(assert) {
		// Act
		await samList.visitAll()
			.searchSoftare(SOFTWARENAME)
			.selectRows();

		await samList.formUtils.selectBasicDropdown('updateSoftwareStatus', STATUSDD.restricted);

		// Assert
		assert.equal(samList.tableRows.objectAt(0).name, SOFTWARENAME);
		assert.equal(samList.tableRows.objectAt(0).status, this.intl.t(STATUSDD.restricted));
	});

	test('Show toaster error on changing the status of a restricted ignored saas software', async function(assert) {
		let errorFlashSpy = spyFlashMessage('danger');
		// mocking application save and throwing error
		this.server.put('/api/_/applications/bulk', () => samsFailure.failures, 403);

		// Act
		await samList.visitAll()
			.searchSoftare('AddressBookManager')
			.selectRows();

		await samList.formUtils.selectBasicDropdown('updateSoftwareStatus', 'fs.applications.list.status_map.restricted');
		// Assert
		assert.ok(await errorFlashSpy.calledTwice, 'Error toaster message is displayed as expected');
	});

	// This test case test the partial success cases where some config are updated while some are not updated
	test('Show both success & error toaster on changing the status of a restricted ignored saas software', async function(assert) {
		let errorFlashSpy = spyFlashMessage('danger');
		let succssFlashSpy = spyFlashMessage('success');
		// mocking application save and throwing error
		this.server.put('/api/_/applications/bulk', () => samsFailure.partialFailures, 200);

		// Act
		await samList.visitAll()
			.searchSoftare('AddressBookManager')
			.selectRows();

		await samList.formUtils.selectBasicDropdown('updateSoftwareStatus', 'fs.applications.list.status_map.restricted');
		// Assert
		assert.ok(await errorFlashSpy.calledOnce, 'Error toaster message is displayed as expected');
		assert.ok(await succssFlashSpy.calledOnce, 'Success toaster message is displayed as expected');
	});


	test('Changing category of a software by choosing an existing category should reflect in the table properly', async function(assert) {
		// Arrange
		this.server.loadFixtures('applicationCategories');

		// Act
		await samList.visitAll()
			.searchSoftare(SOFTWARENAME)
			.selectRows();

		await samList.triggerCategoryModel();
		await samList.formUtils.autocompleteSelectMultiple('assign-category-dd', CATEGORYNAME, 1);
		await samList.submitCategory();

		// Assert
		assert.equal(samList.tableRows.objectAt(0).name, SOFTWARENAME);
		assert.equal(samList.tableRows.objectAt(0).category, CATEGORYNAME);
	});

	test('Changing category of a software by adding a new category should reflect in the table properly', async function(assert) {
		// Arrange
		this.server.loadFixtures('applicationCategories');

		// Act
		await samList.visitAll()
			.searchSoftare(SOFTWARENAME)
			.selectRows();

		await samList.triggerCategoryModel();
		await samList.formUtils.autocompleteSelectMultiple('assign-category-dd', CATEGORYNAMENEW, 1);
		await samList.addCategoryOption();
		await samList.submitCategory();

		// Assert
		assert.equal(samList.tableRows.objectAt(0).name, SOFTWARENAME);
		assert.equal(samList.tableRows.objectAt(0).category, CATEGORYNAMENEW);
	});

});

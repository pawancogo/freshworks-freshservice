import { module, test, skip } from "qunit";
import { currentURL } from "@ember/test-helpers";
import { setupApplicationTest } from "ember-qunit";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from "ember-cli-mirage/test-support";

import Projects from "freshservice/tests/pages/projects";
import ProjectManagement from "freshservice/tests/pages/projects/project-management";

// mock for synergy SDK
const freshSynergyHost = {
	addGuest: function () {},
	setRootURLPath: function () {},
};

const TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	features: ["fr_project"],
	installedApps: {
		freshrelease: {
			fr_account_id: 1,
			domain: "localhost.sample.com",
		},
	},
	subscription: {
		state: 'active'
	},

	isSuspended() {
		return this.subscription && this.subscription.state === 'suspended';
	}
};

const TEST_USER = {
	privileges: ["manage_all_projects"],
	hasActiveFreshId: true,
	isAssumedUser: false
};

const ASSUMED_IDENTITY_USER = {
	privileges: ["manage_all_projects"],
	hasActiveFreshId: true,
	isAssumedUser: true
};

const PROJECT_MANAGEMENT_ACCOUNT = {
	...TEST_ACCOUNT,
}

const PROJECT_MANAGEMENT_ROUTE = '/admin/project-management/admin-settings'

module("Acceptance | projects", function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		window.freshSynergyHost = freshSynergyHost;
	});

	test("visiting projects without feature", async function (assert) {
		let EXPECTED_HEADING_TEXT = this.intl.t("fs.projects.no_access_title");
		let EXPECTED_DESCRIPTION_TEXT = this.intl.t(
			"fs.projects.no_access_description"
		);

		await Projects.visit();

		assert.equal(currentURL(), "/project_management/not_found");

		assert.equal(
			Projects.headingText,
			EXPECTED_HEADING_TEXT,
			"Expected empty state text is shown"
		);

		assert.equal(
			Projects.descriptionText,
			EXPECTED_DESCRIPTION_TEXT,
			"Expected empty state text is shown"
		);
	});

	test("visiting projects with feature but without activation", async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		TEST_USER.hasActiveFreshId = false;
		stubCurrentUser(TEST_USER);

		let EXPECTED_HEADING_TEXT = this.intl.t("fs.projects.activation_title");
		let EXPECTED_DESCRIPTION_TEXT = this.intl.t(
			"fs.projects.activation_description"
		);

		await Projects.visit();

		assert.equal(currentURL(), "/project_management/projects");
		assert.equal(
			Projects.headingText,
			EXPECTED_HEADING_TEXT,
			"Expected empty state text is shown"
		);

		assert.equal(
			Projects.descriptionText,
			EXPECTED_DESCRIPTION_TEXT,
			"Expected empty state text is shown"
		);
	});

	test("visiting projects with assumed identity user", async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(ASSUMED_IDENTITY_USER);

		let EXPECTED_HEADING_TEXT = this.intl.t("fs.projects.no_assumed_user");
		let EXPECTED_DESCRIPTION_TEXT = this.intl.t(
			"fs.projects.revert_identity"
		);

		await Projects.visit();

		assert.equal(currentURL(), "/project_management/projects");

		assert.equal(
			Projects.headingText,
			EXPECTED_HEADING_TEXT,
			"Expected empty state text is shown"
		);

		assert.equal(
			Projects.revertIdentityLink,
			EXPECTED_DESCRIPTION_TEXT,
			"Expected empty state text is shown"
		);
	});

	skip("visiting projects with feature and with activation", async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await Projects.visit();

		assert.equal(currentURL(), "/project_management/projects");

		assert.ok(
			Projects.isIframePresent,
			"Projects contents loaded successfully"
		);
	});

	// Admin -> Project management tests
	skip("visit project management with feature and privileges", async function (assert) {
		stubCurrentAccount(PROJECT_MANAGEMENT_ACCOUNT);
		stubCurrentUser(TEST_USER);

		await ProjectManagement.visit();

		assert.equal(currentURL(), PROJECT_MANAGEMENT_ROUTE);

		assert.ok(
			ProjectManagement.isIframePresent,
			"Project Management contents loaded successfully"
		);
	});

	test('should abort the transition if account subscription is suspended', async function(assert){
		stubCurrentAccount({
			...TEST_ACCOUNT,
			subscription: {
				state: 'suspended'
			}
		});

		try {
      await ProjectManagement.visit();
    } catch (e) {
      assert.equal(e.message, 'TransitionAborted');
    }
	});
});

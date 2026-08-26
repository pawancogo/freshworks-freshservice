import { module, test } from "qunit";
import { setupApplicationTest } from "ember-qunit";
import { setupMirage } from "ember-cli-mirage/test-support";

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import alertDetails from "freshservice/tests/pages/components/module-ams/alert-details";
import safeVisit from "freshservice/tests/lib/safe-visit";

const TEST_USER = {
	privileges: ["view_alerts"],
};

const TEST_ACCOUNT = {
	features: ["alert_management"],
};

module("Acceptance | Component | module-ams | details | privilege-test", function (hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
	});

	hooks.after(function () {
		this.owner.destroy("service:current-user");
		this.owner.destroy("service:current-account");
	});

	// 1. Priv. test
	test("it should redirect in case of no privilege", async function (assert) {
		// Arrange
		stubCurrentUser(); 			// without 'view_alerts' priv
		stubCurrentAccount(); 	// without 'alert_management' feature
		this.server.createList("alert", 1);
		let failureToastrSpy = spyFlashMessage("danger");
		let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.not_allowed");

		// Act - using 'safeVisit()' helper since there is transition.abort in the flow
		let alertId = this.server.db.alerts[0].id;
		await safeVisit(() => alertDetails.visit({id: alertId}));
		// Assert
		assert.ok(failureToastrSpy.calledWith(EXPECTED_TOASTR_MSG),
			"Expected failure toastr is shown"
		);
	});
});

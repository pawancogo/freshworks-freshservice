import { test, skip } from "qunit";
import { setupApplicationTest } from "ember-qunit";
import { setupMirage } from "ember-cli-mirage/test-support";
import Service from "@ember/service";

import { setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import errorResponses from "freshservice/tests/lib/error-responses";
import alertList from "freshservice/tests/pages/components/module-ams/alert-list";
import { HTTP_STATUS_CODES } from "freshservice/constants/http-status-codes";

const TEST_USER = {
	privileges: ["view_alerts"],
};

const TEST_ACCOUNT = {
	features: ["alert_management"],
};

// module("Acceptance | Component | module-ams | list | model-query-failure-test",
// 	function (hooks) {
skip("Acceptance | Component | module-ams | list | model-query-failure-test",
	function (hooks) {
		setupApplicationTest(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(function () {
			stubCurrentUser(TEST_USER);
			stubCurrentAccount(TEST_ACCOUNT);

			this.owner.register("service:socket-actions-rts", Service.extend({}));
			this.owner.register(
				"service:sockets.alert-auto-refresh-rts",
				Service.extend({
					initializeRTSConnection() {},
					closeRTSConnection() {},
				})
			);
		});

		hooks.after(function () {
			this.owner.destroy("service:current-user");
			this.owner.destroy("service:current-account");
		});

		// 1. 500 check
		test("it should show error toastr in case of model query call failure (500)", async function (assert) {
			// Arrange
			let failureToastrSpy = spyFlashMessage("danger");
			let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.service_unavailable");
			let EXPECTED_EMPTY_STATE_TEXT = this.intl.t("fs.ams.no_data_in_view");
			const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;

			this.server.createList("alert", 1);
			this.server.get("/alerts", errorResponses[ERROR_TYPE], +ERROR_TYPE);

			// Act
			await alertList.visit();

			// Assert
			assert.ok(
				failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
				"Expected failure toastr is shown"
			);
			assert.equal(
				alertList.emptyStateText,
				EXPECTED_EMPTY_STATE_TEXT,
				"Expected empty state text is shown"
			);
		});

		// 2. Someother error check
		test("it should show error toastr in case of model query call failure", async function (assert) {
			// Arrange
			let failureToastrSpy = spyFlashMessage("danger");
			let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.something_went_wrong");
			let EXPECTED_EMPTY_STATE_TEXT = this.intl.t("fs.ams.no_data_in_view");
			const ERROR_TYPE = HTTP_STATUS_CODES.Unauthorized;

			this.server.createList("alert", 1);
			this.server.get("/alerts", errorResponses[ERROR_TYPE], +ERROR_TYPE);

			// Act
			await alertList.visit();

			// Assert
			assert.ok(
				failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
				"Expected failure toastr is shown"
			);
			assert.equal(
				alertList.emptyStateText,
				EXPECTED_EMPTY_STATE_TEXT,
				"Expected empty state text is shown"
			);
		});
	}
);

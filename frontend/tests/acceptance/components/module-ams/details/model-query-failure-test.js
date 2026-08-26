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
import alertDetails from "freshservice/tests/pages/components/module-ams/alert-details";
import { HTTP_STATUS_CODES } from "freshservice/constants/http-status-codes";

const TEST_USER = { privileges: ["view_alerts"] };
const TEST_ACCOUNT = { features: ["alert_management"] };

// TODO:: NEED TO REVISIT
// module( "Acceptance | Component | module-ams | details | model-query-failure-test", function (hooks) {
skip( "Acceptance | Component | module-ams | details | model-query-failure-test",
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

		// 1. 500 error check
		test("it should show error toastr in case of model findRecord failure (500)", async function (assert) {
			// Arrange
			let failureToastrSpy = spyFlashMessage("danger");
			let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.service_unavailable");
			const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;

			this.server.createList("alert", 1);
			let alertId = this.server.db.alerts[0].id;
			this.server.get(`/alerts/${alertId}`, errorResponses[ERROR_TYPE], +ERROR_TYPE);

			// Act
			await alertDetails.visit({ id: alertId });

			// Assert
			assert.ok(
				failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG),
				"Expected failure toastr is shown"
			);
		});

		// 2. 404 error check
		test("it should show error toastr in case of model findRecord failure (404)", async function (assert) {
			// Arrange
			let failureToastrSpy = spyFlashMessage("danger");
			let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.generic_error");
			const ERROR_TYPE = HTTP_STATUS_CODES.NotFound;

			this.server.createList("alert", 1);
			let alertId = this.server.db.alerts[0].id;
			this.server.get(`/alerts/${alertId}`, errorResponses[ERROR_TYPE], +ERROR_TYPE);

			// Act
			await alertDetails.visit({ id: alertId });

			// Assert
			assert.equal(
				failureToastrSpy.firstCall.firstArg,
				EXPECTED_TOASTR_MSG,
				"Expected failure toastr is shown"
			);
		});

		// 3. Some other error
		test("it should show error toastr in case of model findRecord failure", async function (assert) {
			// Arrange
			let failureToastrSpy = spyFlashMessage("danger");
			let EXPECTED_TOASTR_MSG = this.intl.t("fs.errors.something_went_wrong");
			const ERROR_TYPE = HTTP_STATUS_CODES.Unauthorized;

			this.server.createList("alert", 1);
			let alertId = this.server.db.alerts[0].id;
			this.server.get(`/alerts/${alertId}`, errorResponses[ERROR_TYPE], +ERROR_TYPE);

			// Act
			await alertDetails.visit({ id: alertId });

			// Assert
			assert.equal(
				failureToastrSpy.firstCall.firstArg,
				EXPECTED_TOASTR_MSG,
				"Expected failure toastr is shown"
			);
		});
	}
);

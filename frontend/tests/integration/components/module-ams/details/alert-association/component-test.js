import { test, skip } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";
import { A } from "@ember/array";

import { setupTranslations } from "freshservice/tests/lib/intl";
import { setLocaleAndTimeZoneForMoment } from "freshservice/tests/lib/set-locale-timezone-moment";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import alertDetails from "freshservice/tests/pages/components/module-ams/alert-details";
import { TICKET_PRIORITY_VALUE_BY_KEY, TICKET_STATUSES } from "freshservice/constants/ticket";
import { INCIDENT_ID_PREFIX } from "freshservice/constants/app-constants";
import TimeUtil from "freshservice/utils/time-util";

function capitalize(str) {
  const lower = str.toLowerCase();
  return str.charAt(0).toUpperCase() + lower.slice(1);
}

const TEST_USER = {
	privileges: ["manage_alerts"],
};

const TEST_ACCOUNT = {
	features: ["alert_management"],
};

const TEST_ALERT = {
	additionalInfo: {},
	archived:false,
	createdAt: "2020-07-17T12:09:24Z",
	description: "Sample Description 44",
	display_id:117,
	human_display_id: "INC-117",
	incidentId: "375", // has a matching tickets entry in fixtures
	id: 117,
	integrationId: 1,
	integrationName: "CI 1",
	message: "Sample Message 84",
	metricName: "RAM 84",
	metricValue: "100%",
	node: "SWITCH 84",
	occurrenceTime: "2020-05-02T18:30:00Z",
	priority: 4,
	resource: "CPU 84",
	requester: { name: "Support Man", id: 1 },
	severity: "error",
	sourceName: "Webhook",
	state: "resolved",
	status: 2,
	subject: "Sample Message 84",
	tags: ["tag1", "tag2", "tag3"],
	updatedAt: "2020-07-30T15:14:55Z",
};

const TEST_ALERT_WITHOUT_INCIDENT_ID = {
	id: 117,
	resource: "CPU 84",
	metricName: "RAM 84",
	node: "SWITCH 84",
	severity: "error",
	message: "Sample Message 84",
	state: "resolved",
	tags: ["tag1", "tag2", "tag3"],
	additionalInfo: {},
	incidentId: null,
	metricValue: "100%",
	createdAt: "2020-07-17T12:09:24Z",
	updatedAt: "2020-07-30T15:14:55Z",
	occurrenceTime: "2020-05-02T18:30:00Z",
	integrationId: 1,
	subject: "Sample Message 84",
	description: "Sample Description 44",
	integrationName: "CI 1",
	sourceName: "Webhook",
}

async function renderComponent() {
	await render(hbs`<ModuleAms::Details::AlertAssociation
		@model={{model}}
		@ticketStatuses={{ticketStatuses}}
	/>`);
}

// Need to do whole revamp as per the new factories and UI
skip("Integration | Component | module-ams | details | alert-association",
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);
		setLocaleAndTimeZoneForMoment(hooks);

		hooks.beforeEach(function () {
			stubCurrentUser(TEST_USER);
			stubCurrentAccount(TEST_ACCOUNT);

			this.server.loadFixtures("tickets");
			this.server.loadFixtures("users");
		});

		hooks.afterEach(function () {
			this.owner.destroy("service:current-user");
			this.owner.destroy("service:current-account");
		});

		// 1. Basic render test
		test("it renders the incident card in expected format", async function (assert) {
			// Arrange
			const store = this.owner.lookup("service:store");
			const moment = this.owner.lookup("service:moment");
			const storeRecord = store.createRecord("alert", TEST_ALERT);
			const mockTicket = A(this.server.db.tickets).findBy("display_id", +TEST_ALERT.incidentId);
			const mockUser = A(this.server.db.users).findBy("id", mockTicket.requester_id + "");
			const mockTicketData = {
				url: `/a/tickets/${mockTicket.id}`,
				displayId: `${INCIDENT_ID_PREFIX}${mockTicket.id}`,
				dueBy: this.intl.t("fs.ams.bulk_actions.ticket_date", {
					due_by: TimeUtil.getRelativeDateToNow(mockTicket.due_by, moment),
				}),
				createdAtRelative: TimeUtil.getRelativeDateFromNow(mockTicket.created_at, moment),
				priority: capitalize(TICKET_PRIORITY_VALUE_BY_KEY[mockTicket.priority]),
				status: TICKET_STATUSES[mockTicket.status],
				subject: mockTicket.subject,
			};

			this.set("model", storeRecord);
			this.set("ticketStatuses", TICKET_STATUSES);

			// Act
			await renderComponent();

			// Assert
			assert.ok(
				alertDetails.isIncidentAssociationCardVisible,
				"Associated incident card is visible"
			);
			assert.equal(
				alertDetails.associationIncDisplayIdText,
				mockTicketData.displayId,
				"Incident id is displayed in expected format"
			);
			assert.equal(
				alertDetails.associationIncSubjectText,
				mockTicketData.subject,
				"Subject is displayed as expected"
			);
			assert.equal(
				alertDetails.associationIncPriorityext,
				mockTicketData.priority,
				"Priority is displayed as expected"
			);
			assert.equal(
				alertDetails.associationIncStatusText,
				mockTicketData.status,
				"Status is displayed as expected"
			);
			assert.equal(
				alertDetails.associationIncRequesterText,
				mockUser.name,
				"Requester name is displayed as expected"
			);
			assert.equal(
				alertDetails.associationIncCreatedAtDateText.replace(",", ""),
				mockTicketData.createdAtRelative,
				"Incident created at date is displayed as expected"
			);
			assert.equal(
				alertDetails.associationIncDueByDateText,
				mockTicketData.dueBy,
				"Incident due by date is displayed as expected"
			);
		});

		// 2. fetchTicket call failure toastr check
		skip("it should display error toastr in case of fetchTicket call failure", async function (assert) {
			// Arrange
			const store = this.owner.lookup("service:store");
			const storeRecord = store.createRecord("alert", TEST_ALERT);
			const failureToastrSpy = spyFlashMessage("danger");
			this.server.get("api/_/tickets/:id", () => {
				// return new Error(500, {}, {});
				throw Error({})
			});
			this.set("model", storeRecord);
			this.set("ticketStatuses", TICKET_STATUSES);

			// Act
			await renderComponent();

			// Assert
			assert.ok(
				failureToastrSpy.calledOnce,
				"Expected failure toaster is shown"
			);
			assert.equal(
				failureToastrSpy.displayName,
				"danger",
				"Displayed toastr is of type 'danger' as expected"
			);
		});

		// 3. empty case check
		test("it should not break when there is no incident id in the alert", async function (assert) {
			// Arrange
			const store = this.owner.lookup("service:store");
			const storeRecord = store.createRecord("alert", TEST_ALERT_WITHOUT_INCIDENT_ID);

			this.set("model", storeRecord);
			this.set("ticketStatuses", TICKET_STATUSES);

			// Act
			await renderComponent();

			// Assert
			assert.equal(alertDetails.associationCardText, "", "Parent container is empty as expected");
		});
	}
);

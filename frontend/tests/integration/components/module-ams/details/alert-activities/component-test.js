import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import { module, test } from 'qunit';
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setLocaleAndTimeZoneForMoment } from "freshservice/tests/lib/set-locale-timezone-moment";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import ALERT_ACTIVITIES_PAGE from "freshservice/tests/pages/components/module-ams/alert-activities";

async function renderComponent() {
	await render(hbs`<ModuleAms::Details::AlertActivities @alert = {{this.model}}/>`);
}

module("Integration | Component | module-ams | alert-details | activities", function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setLocaleAndTimeZoneForMoment(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('agents_groups');
		this.set("model", this.server.create('alert'));
		this.store.pushPayload({...agentGroups});
		this.server.createList('user', 5);

		stubCurrentAccount();
	});

	test("it should display the alert activities", async function (assert) {

		// Act
		await renderComponent();

		// Assert
		assert.equal(ALERT_ACTIVITIES_PAGE.alertCreateText,this.intl.t('fs.ams.activities.events.alert.alert_create', {"actor":"System", "status": this.intl.t('fs.common.open')}), "Alert Created text present as expected");
		assert.equal(ALERT_ACTIVITIES_PAGE.alertStatusChange, this.intl.t('fs.ams.activities.events.alert.alert_status_change.only', {"actor":"Thamaraiselvan","status":`${this.intl.t('fs.common.resolved')}`}), "Alert status resolved text present as expected"),
		assert.equal(ALERT_ACTIVITIES_PAGE.alertReopenedUnacknowledge, this.intl.t('fs.ams.activities.events.alert.alert_status_change.alert_acknowledge_change', {"actor":"System"}), "Alert reopened and unacknowledged text present as expected"),
		assert.equal(ALERT_ACTIVITIES_PAGE.alertAcknowledgeChange, this.intl.t('fs.ams.activities.events.alert.alert_acknowledge_change', {"actor":"Thamaraiselvan"}), "Alert acknowledged text present as expected"),
		assert.equal(ALERT_ACTIVITIES_PAGE.alertIncidentAssociation, this.intl.t('fs.ams.activities.events.incidents.alert_incident_association_new', {"incident":"#INC-10"}), "Alert associated to incident text present as expected"),
		assert.equal(ALERT_ACTIVITIES_PAGE.alertNoteCreate, this.intl.t('fs.ams.activities.events.note.alert_note_create', {"actor":"Freddy"}),  "Alert note added text present as expected"),
		assert.equal(ALERT_ACTIVITIES_PAGE.alertNoteUpdate, this.intl.t('fs.ams.activities.events.note.alert_note_update', {"actor":"Thamaraiselvan"}), "Alert note updated text present as expected"),
		assert.equal(ALERT_ACTIVITIES_PAGE.alertNoteDestroy, this.intl.t('fs.ams.activities.events.note.alert_note_destroy', {"actor":"Thamaraiselvan"}), "Alert note deleted text present as expected"),
		assert.equal(ALERT_ACTIVITIES_PAGE.alertRuleExecution, this.intl.t('fs.ams.activities.events.alert_rule.system_execution', {"actor":"System","alert_rule":"Default Rule"}), "Executed alert rule text present as expected")
		assert.equal(ALERT_ACTIVITIES_PAGE.alertSuppressed, this.intl.t('fs.ams.activities.events.alert.alert_suppressed'), "Alert Suppressed text present as expected");
		assert.equal(ALERT_ACTIVITIES_PAGE.alertUnsuppressed, this.intl.t('fs.ams.activities.events.alert.alert_unsuppressed'), "Alert Unsuppressed text present as expected");
	});

	test("it should display the workflow activities with all its subactions", async function(assert) {
		await renderComponent();

		assert.equal(
			ALERT_ACTIVITIES_PAGE.alertWorkflowTitle,
			this.intl.t('fs.ams.activities.events.workflow.title', {
				wf_name:"Alert Workflow",
				event_name:"Alert is raised"
			}),
			"Executed alert workflow title is present as expected"
		);

		assert.equal(ALERT_ACTIVITIES_PAGE.alertWorkflowChildActions.length, 11, "Showed Send Email child actions for both users and external emails")
		assert.equal(
			ALERT_ACTIVITIES_PAGE.alertWebrequest,
			this.intl.t('fs.ams.activities.events.workflow.web_request', {
				user: "System",
				webrequest:"Webhook"
			}),
			"Executed webrequest child activity is present as expected"
		);
		assert.equal(
			ALERT_ACTIVITIES_PAGE.alertTimer,
			this.intl.t('fs.ams.activities.events.workflow.timer', {
				user: "System",
				timer_date: "Sat, 20 Mar 6:11 AM"
			}),
			"Executed timer child activity is present as expected"
		);
		assert.equal(
			ALERT_ACTIVITIES_PAGE.alertSuppressionEvent,
			this.intl.t('fs.ams.activities.events.workflow.alert_suppressed', {user: "System"}),
			"Alert suppression event is present as expected"
		);
		assert.equal(
			ALERT_ACTIVITIES_PAGE.alertWaitingEvent,
			this.intl.t('fs.ams.activities.events.workflow.waiting_event', {
				event_name: "Web Request Response Event"
			}),
			"Waiting for webrequest response is present as expected"
		)
	})

	test("it should display the alert create with suppress activities if alert is suppressed while alert creation", async function(assert) {
		await renderComponent();
		const assetLinkName='#ASSET-2';
		const mwLinkName='Change MW 2';
		assert.equal(ALERT_ACTIVITIES_PAGE.alertCreateAndSuppressActions.length, 2, "Showed alert create and suppress actions")
		assert.equal(ALERT_ACTIVITIES_PAGE.alertCreateAndSuppressActions.objectAt(0).text, this.intl.t('fs.ams.activities.events.alert.alert_create', {"actor":"System", "status": this.intl.t('fs.common.open')}), "Alert created text present as expected");
		assert.equal(ALERT_ACTIVITIES_PAGE.alertCreateAndSuppressActions.objectAt(1).text, this.intl.t('fs.ams.activities.events.alert.alert_suppressed_with_asset_mw', { mwLink: mwLinkName, assetLink: assetLinkName }), "Alert suppressed when create due to mw text present as expected");
	});

})

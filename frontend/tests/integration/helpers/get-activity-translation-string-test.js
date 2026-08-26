import { module, test  } from "qunit";
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import hbs from "htmlbars-inline-precompile";
import { setupTranslations } from 'freshservice/tests/lib/intl';

const LINK_DETACH_OBJECT = {
	parent_id: 1,
	comment_id: 1,
	parent_type: "change",
	comment_type: "Problem"
}

module("Integration | Helper | get-activity-translation-string", function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.intl = this.owner.lookup('service:intl');
		this.set('payload', {
			id: 2,
			object_id: 3,
			title: "What’s wrong with my email?",
			actions: [{
				type: "logged_user_ticket",
				content: {
					responder: { id: 5, data: "Andrea" }
				}
			}],
			object_type: "Helpdesk::Ticket",
			performed_at: "2024-05-28T06:16:25Z",
			performer: {
				type: "user",
				performer_type: {
					id: 1,
					name: "Support",
					avatar: null,
					is_agent: true,
					deleted: false,
					job_title: null,
					email: "sample@freshservice.com",
					phone: null,
					mobile: null
				}
			}
		});

		this.set('enabledFeatures', {});
	});

	async function setActionAndRender(context, actions) {
		context.set('payload', {
			...context.payload,
			actions
		});
		await render(hbs`{{get-activity-translation-string this.payload this.enabledFeatures}}`);
	}

	test('it translates Helpdesk::Ticket activity payload', async function(assert) {

		await setActionAndRender(this, [{
			type: "property_update",
			content: { status_name: "Test Status" }
		}])
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.status_change:(\"data\":\"<b>Test Status</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket status change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { priority_name: "Test Priority" }
		}])
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.priority_change:(\"data\":\"<b>Test Priority</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket priority change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { urgency_name: "Test Urgency" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.urgency_change:(\"data\":\"<b>Test Urgency</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket urgency change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { impact_name: "Test Impact" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.impact_change:(\"data\":\"<b>Test Impact</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket impact change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { source_name: "Test Source" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.source_change:(\"data\":\"<b>Test Source</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket source change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { ticket_type: "Test Ticket Type" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.ticket_type_change:(\"data\":\"<b>Test Ticket Type</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket type change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { category_name: "Test Category" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.category_change:(\"data\":\"<b>Test Category</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket category change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { sub_category_name: "Test Sub-category" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.sub_category_change:(\"data\":\"<b>Test Sub-category</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket sub category change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { item_category_name: "Test Item Category" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.item_category_change:(\"data\":\"<b>Test Item Category</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket item category change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: {
				responder: { id: 1, data: "Support", reassigned: true }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.reassigned:(\"data\":\"<a href=\"/users/1\" data-pjax=\"#body-container\">Support</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket reassigned");

		await setActionAndRender(this, [{
			type: "property_update",
			content: {
				responder: { id: 1, data: "Support", reassigned: false }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.assigned:(\"data\":\"<a href=\"/users/1\" data-pjax=\"#body-container\">Support</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket assigned");

		await setActionAndRender(this, [{
			type: "property_update",
			content: {
				responder: { id: null }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.assigned_to_nobody:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket assigned to nobody");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { group_name: null }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.group_change_none:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket group change to none");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { group_name: "Test Group" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.group_change:(\"data\":\"<b>Test Group</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket group change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: {
				department_name: "Test Department",
				msp_enabled: true
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.department_updated_msp:(\"data\":\"<b>Test Department</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket department updated msp");

		await setActionAndRender(this, [{
			type: "property_update",
			content: {
				department_name: "Test Department",
				msp_enabled: false
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.department_updated:(\"data\":\"<b>Test Department</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket department updated");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { due_by: "Wed, 22 May, 2024 12:53 PM" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.due_date_updated:(\"data\":\"<b>Wed, 22 May, 2024 12:53 PM</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket due date updated");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { planned_start_date: "Wed, 22 May, 2024 12:53 PM" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.planned_start_date_change:(\"data\":\"<b>Wed, 22 May, 2024 12:53 PM</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket planned start date change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { planned_start_date: null }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.planned_start_date_change_none:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket planned start date change to none");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { planned_end_date: "Wed, 22 May, 2024 12:53 PM" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.planned_end_date_change:(\"data\":\"<b>Wed, 22 May, 2024 12:53 PM</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket planned end date change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { planned_end_date: null }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.planned_end_date_change_none:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket planned end date change to none");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { planned_effort: "4" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.planned_effort_change:(\"data\":\"<b>4</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket planned effort change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { planned_effort: null }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.planned_effort_change_none:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket planned effort change to none");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { change_type_name: "Test Type" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.change_type_change:(\"data\":\"<b>Test Type</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket change type");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { start_date: "Wed, 22 May, 2024 12:53 PM" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.planned_start_date_change:(\"data\":\"<b>Wed, 22 May, 2024 12:53 PM</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket planned start date change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { start_date: null }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.planned_start_date_change_none:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket planned start date change to none");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { end_date: "Wed, 22 May, 2024 12:53 PM" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.planned_end_date_change:(\"data\":\"<b>Wed, 22 May, 2024 12:53 PM</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket planned end date change");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { end_date: null }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.planned_end_date_change_none:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket planned end date change to none");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { risk_type: "Test Risk" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.risk_type_change:(\"data\":\"<b>Test Risk</b>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket risk type change");

		await setActionAndRender(this, [{
			type: "tickets_timesheet",
			content: {
				timesheet: { new_sheet: true, timer_running: true }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.timesheet.new:(\"itil_comment_path\":\"<a href=\"/a/tickets/3?current_tab=timesheets\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"timesheets\"))) >Timesheet</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket new timesheet");

		await setActionAndRender(this, [{
			type: "tickets_timesheet",
			content: {
				timesheet: { new_sheet: false, timer_running: false }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.timesheet.timer_stopped:(\"itil_comment_path\":\"<a href=\"/a/tickets/3?current_tab=timesheets\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"timesheets\"))) >Timesheet</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket timesheet timer stopped");

		await setActionAndRender(this, [{
			type: "note",
			content: {
				note: { id: 1, to_emails: "test@email.com", source: "email", incoming: true }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.conversation.in_email:(\"convo_path\":\"<a href=\"/a/tickets/3?focus_conversation=1\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"focus_conversation\":1))) >email response</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\",\"to_emails\":\"test@email.com\")", "It correctly generates activity translation string for ticket conversation in email");

		await setActionAndRender(this, [{
			type: "note",
			content: {
				note: { id: 1, to_emails: "test@email.com", source: "email", incoming: false, private: true }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.conversation.out_email_private:(\"convo_path\":\"<a href=\"/a/tickets/3?focus_conversation=1\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"focus_conversation\":1))) >forwarded</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\",\"to_emails\":\"test@email.com\")", "It correctly generates activity translation string for ticket conversation out email private");

		await setActionAndRender(this, [{
			type: "note",
			content: {
				note: { id: 1, to_emails: "test@email.com", source: "email", incoming: false, private: false }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.conversation.out_email:(\"convo_path\":\"<a href=\"/a/tickets/3?focus_conversation=1\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"focus_conversation\":1))) >reply</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\",\"to_emails\":\"test@email.com\")", "It correctly generates activity translation string for ticket conversation out email");

		await setActionAndRender(this, [{
			type: "note",
			content: {
				note: { id: 1, to_emails: "test@email.com", source: "forward" }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.conversation.out_email_private_note_fwd:(\"convo_path\":\"<a href=\"/a/tickets/3?focus_conversation=1\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"focus_conversation\":1))) >forwarded</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\",\"to_emails\":\"test@email.com\")", "It correctly generates activity translation string for ticket conversation out email private note forward");

		await setActionAndRender(this, [{
			type: "note",
			content: {
				note: { id: 1, to_emails: "test@email.com", source: "reply" }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.conversation.out_email_private_note_reply:(\"convo_path\":\"<a href=\"/a/tickets/3?focus_conversation=1\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"focus_conversation\":1))) >reply</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\",\"to_emails\":\"test@email.com\")", "It correctly generates activity translation string for ticket conversation out email private note reply");

		await setActionAndRender(this, [{
			type: "note",
			content: {
				note: { id: 1, to_emails: "test@email.com", source: "feedback" }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.conversation.cssurvey:(\"convo_path\":\"<a href=\"/a/tickets/3?focus_conversation=1\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"focus_conversation\":1))) >Customer Satisfaction Survey</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\",\"to_emails\":\"test@email.com\")", "It correctly generates activity translation string for ticket conversation cssurvey");

		await setActionAndRender(this, [{
			type: "note",
			content: {
				note: { id: 1, to_emails: "test@email.com", source: "default" }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.conversation.note:(\"convo_path\":\"<a href=\"/a/tickets/3?focus_conversation=1\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"focus_conversation\":1))) >note</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\",\"to_emails\":\"test@email.com\")", "It correctly generates activity translation string for ticket conversation note");

		await setActionAndRender(this, [{
			type: "requested_item_deleted",
			content: { item_name: "Test Item" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.requested_item.deleted:(\"item_name\":\"'Test Item'\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket requested item deleted");

		await setActionAndRender(this, [{
			type: "requested_item_initial",
			content: { item_name: "Test Item" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.requested_item.initial:(\"item_name\":\"'Test Item'\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket requested item initial");

		await setActionAndRender(this, [{
			type: "requested_item_stage",
			content: { item_name: "Test Item", stage: "Test Stage" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.requested_item.stage:(\"item_name\":\"'Test Item'\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\",\"stage\":\"'Test Stage'\")", "It correctly generates activity translation string for ticket requested item stage");

		await setActionAndRender(this, [{
			type: "new_ticket"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.new_ticket:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for new ticket");

		await setActionAndRender(this, [{
			type: "deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.deleted:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for deleted ticket");

		await setActionAndRender(this, [{
			type: "restored"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.restored:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for restored ticket");

		await setActionAndRender(this, [{
			type: "schedule_meeting"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.schedule_meeting:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket schedule meeting");

		await setActionAndRender(this, [{
			type: "execute_scenario",
			content: { scenario_name: "Test Scenario" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.execute_scenario:(\"data\":\"'Test Scenario'\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket execute scenario");

		await setActionAndRender(this, [{
			type: "logged_user_ticket",
			content: {
				responder: { id: 1, data: "Support" }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.logged_user_ticket:(\"data\":\"<a href=\"/users/1\" data-pjax=\"#body-container\">Support</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for logged user ticket");

		await setActionAndRender(this, [{
			type: "incident_link_problem",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.linked_to_problem:(\"itil_comment_path\":\"<a href=\"/a/tickets/3?current_tab=associations\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket incident link problem");

		await setActionAndRender(this, [{
			type: "incident_detach_problem",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.detached_from_problem:(\"itil_comment_path\":\"<a href=\"/a/tickets/3?current_tab=associations\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket incident detach problem");

		await setActionAndRender(this, [{
			type: "incident_caused_detach",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.detached_from_problem:(\"itil_comment_path\":\"<a href=\"/a/tickets/3?current_tab=associations\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket incident caused detach");

		await setActionAndRender(this, [{
			type: "incident_caused_link",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.linked_to_problem:(\"itil_comment_path\":\"<a href=\"/a/tickets/3?current_tab=associations\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket incident caused link");

		await setActionAndRender(this, [{
			type: "incident_initiate_detach",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.detached_from_problem:(\"itil_comment_path\":\"<a href=\"/a/tickets/3?current_tab=associations\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket incident initiate detach");

		await setActionAndRender(this, [{
			type: "incident_initiate_link",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.linked_to_problem:(\"itil_comment_path\":\"<a href=\"/a/tickets/3?current_tab=associations\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket incident initiate link");

		await setActionAndRender(this, [{
			type: "project_link_incident"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.linked_to_project:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket linked to project");

		await setActionAndRender(this, [{
			type: "project_detach_incident"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.detached_from_project:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\")", "It correctly generates activity translation string for ticket detached from project");

		await setActionAndRender(this, [{
			type: "ticket_split_source",
			content: {
				source_ticket_id: 9,
				title: "Test Title"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.ticket_split:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\",\"other_ticket_path\":\"<a href=\"/a/tickets/9\" data-pjax=\"#body-container\">Test Title(#9)</a>\")", "It correctly generates activity translation string for ticket split");

		await setActionAndRender(this, [{
			type: "ticket_merge_target",
			content: {
				target_ticket_id: 9,
				title: "Test Title"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.tickets.ticket_merge:(\"notable_path\":\"<a href=\"/a/tickets/3\" data-ember-transition=(\"name\":\"tickets.show.index\",\"models\":3) >What’s wrong with my email?</a>\",\"other_ticket_path\":\"<a href=\"/a/tickets/9\" data-pjax=\"#body-container\">Test Title(#9)</a>\")", "It correctly generates activity translation string for ticket merge");

		await setActionAndRender(this, [{
			type: "task_new",
			content: {
					parent_id: 1,
					comment_id: 9820,
					parent_type: "Helpdesk::Ticket",
					comment_type: "task",
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1"
			}
		}]);
		assert.dom(this.element).hasTextContaining('itil_comment_path":"<a href="/a/tickets/3?current_tab=tasks" data-ember-transition=("name":"tickets.show.index","models":3,"options":("queryParams":("current_tab":"tasks"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>","notable_path":"<a href="/a/tickets/3" data-ember-transition=("name":"tickets.show.index","models":3) >What’s wrong with my email?</a');

	});

	test('it translates Solution::Article activity payload', async function(assert) {
		this.set('payload', {
			...this.payload,
			id: 1,
			object_id: 1,
			object_type: "Solution::Article",
			title: "Password Management Policy"
		});
		await render(hbs`{{get-activity-translation-string this.payload this.enabledFeatures}}`);
		assert.dom(this.element).hasTextContaining("t:fs.activities.solutions.new:(\"notable_path\":\"<a href=\"/a/solutions/articles/1\" data-ember-transition=(\"name\":\"solutions.articles.show\",\"models\":1) >Password Management Policy</a>\")", "It correctly generates activity translation string for new solution");
	});

	test('it translates User activity payload', async function(assert) {
		this.set('payload', {
			...this.payload,
			object_type: "User",
			title: "Test User Title",
			actions: [{
				type: "user_forget",
				content: { user_name: "Andrea" }
			}]
		});
		await render(hbs`{{get-activity-translation-string this.payload this.enabledFeatures}}`);
		assert.dom(this.element).hasTextContaining("t:fs.activities.user.forget:(\"user_name\":\"<a href=\"/users/3\" data-pjax=\"#body-container\">Andrea</a>\")", "It correctly generates activity translation string for user forget");

		await setActionAndRender(this, [{
			type: "user_analytics_in",
			content: { user_name: "Andrea" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.user.analytics_opt_in:(\"user_name\":\"<a href=\"/users/3\" data-pjax=\"#body-container\">Andrea</a>\")", "It correctly generates activity translation string for user analytics opt in");

		await setActionAndRender(this, [{
			type: "user_analytics_out",
			content: { user_name: "Andrea" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.user.analytics_opt_out:(\"user_name\":\"<a href=\"/users/3\" data-pjax=\"#body-container\">Andrea</a>\")", "It correctly generates activity translation string for user analytics opt out");
	});

	test('it translates Itil::Announcement activity payload', async function(assert) {
		this.set('payload', {
			...this.payload,
			object_type: "Itil::Announcement",
			title: "Test announcement 1",
			actions: [{
				type: "new_topic",
				content: {
					path: "/itil/announcements/1",
					url_params: {
						id: 1,
						path_generator: "itil_announcement_path"
					},
					title: "Test announcement 1"
				}
			}]
		});
		await render(hbs`{{get-activity-translation-string this.payload this.enabledFeatures}}`);
		assert.dom(this.element).hasTextContaining("t:fs.activities.announcement.new_topic:(\"notable_path\":\"<a href=\"/a/dashboard/announcements/3\" data-ember-transition=(\"name\":\"dashboard.announcement\",\"models\":1) >'Test announcement 1</a>\")", "It correctly generates activity translation string for new announcement");

		await setActionAndRender(this, [{
			type: "delete_topic",
			content: {
				path: "/itil/announcements/1",
				url_params: {
					id: 1,
					path_generator: "itil_announcement_path"
				},
				title: "Test announcement 1"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.announcement.delete_topic:(\"notable_path\":\"<b>'Test announcement 1</b>\")", "It correctly generates activity translation string for delete announcement");
	});

	test('it translates Itil::Change activity payload', async function(assert) {
		this.set('payload', {
			...this.payload,
			object_type: "Itil::Change",
			title: "Test title",
			actions: [{
				type: "new_change"
			}]
		});
		await render(hbs`{{get-activity-translation-string this.payload this.enabledFeatures}}`);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for new change");

		await setActionAndRender(this, [{
			type: "new_problem"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for new problem");

		await setActionAndRender(this, [{
			type: "new_release"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for new release");

		await setActionAndRender(this, [{
			type: "deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.deleted:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for deleted change");

		await setActionAndRender(this, [{
			type: "restored"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.restored:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for restored change");

		await setActionAndRender(this, [{
			type: "changes_timesheet"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.timesheet_new:(\"itil_comment_path\":\"<a href=\"/a/changes/3#timesheets\" data-pjax=\"#body-container\">Timesheet</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for timesheet new change");

		await setActionAndRender(this, [{
			type: "problems_timesheet"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.timesheet_new:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=timesheets\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"timesheets\"))) >Timesheet</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for problems timesheet new change");

		await setActionAndRender(this, [{
			type: "releases_timesheet"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.timesheet_new:(\"itil_comment_path\":\"<a href=\"/a/changes/3#timesheets\" data-pjax=\"#body-container\">Timesheet</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for releases timesheet new change");

		await setActionAndRender(this, [{
			type: "article_added"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.article.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for article added");

		await setActionAndRender(this, [{
			type: "article_deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.article.deleted:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for article deleted");

		await setActionAndRender(this, [{
			type: "cause_added"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.cause.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for cause added");

		await setActionAndRender(this, [{
			type: "cause_deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.cause.deleted:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for cause deleted");

		await setActionAndRender(this, [{
			type: "symptom_added"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.symptom.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for symptom added");

		await setActionAndRender(this, [{
			type: "symptom_deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.symptom.deleted:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for symptom deleted");

		await setActionAndRender(this, [{
			type: "rollout_plan_added"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.rollout_plan.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for rollout plan added");

		await setActionAndRender(this, [{
			type: "rollout_plan_deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.rollout_plan.deleted:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for rollout plan deleted");

		await setActionAndRender(this, [{
			type: "backout_plan_added"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.backout_plan.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for backout plan added");

		await setActionAndRender(this, [{
			type: "backout_plan_deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.backout_plan.deleted:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for backout plan deleted");

		await setActionAndRender(this, [{
			type: "impact_added"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.impact.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for impact added");

		await setActionAndRender(this, [{
			type: "impact_deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.impact.deleted:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for impact deleted");

		await setActionAndRender(this, [{
			type: "reason_added"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.reason.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for reason added");

		await setActionAndRender(this, [{
			type: "reason_deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.reason.deleted:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for reason deleted");

		await setActionAndRender(this, [{
			type: "build_plan_added"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.build_plan.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for build plan added");

		await setActionAndRender(this, [{
			type: "build_plan_deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.build_plan.deleted:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for build plan deleted");

		await setActionAndRender(this, [{
			type: "test_plan_added"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.test_plan.new:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for test plan added");

		await setActionAndRender(this, [{
			type: "test_plan_deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.test_plan.deleted:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for test plan deleted");

		await setActionAndRender(this, [{
			type: "logged_user_change",
			content: {
				responder: {
					id: 111509,
					data: "Test responder"
				}
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.logged_user_change:(\"data\":\"<a href=\"111509\" data-pjax=\"#body-container\">Test responder</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for logged user change");

		await setActionAndRender(this, [{
			type: "logged_user_problem",
			content: {
				responder: {
					id: 111509,
					data: "Test responder"
				}
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.logged_user_problem:(\"data\":\"<a href=\"111509\" data-pjax=\"#body-container\">Test responder</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for logged user problem");

		await setActionAndRender(this, [{
			type: "itil_note_added"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.note.new:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=notes\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"notes\"))) >Note</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for itil note added");

		await setActionAndRender(this, [{
			type: "itil_note_deleted"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.note.deleted:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=notes\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"notes\"))) >Note</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for itil note deleted");

		await setActionAndRender(this, [{
			type: "property_update",
			content: { risk_type: "Test Risk" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.risk_type_change:(\"data\":\"<b>Test Risk</b>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for risk type property update");

		await setActionAndRender(this, [{
			type: "problem_link_change",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.linked_to_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for problem link change");

		await setActionAndRender(this, [{
			type: "problem_detach_change",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.detached_from_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for problem detach change");

		await setActionAndRender(this, [{
			type: "change_link_problem",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.linked_to_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for change link problem");

		await setActionAndRender(this, [{
			type: "change_detach_problem",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.detached_from_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for change detach problem");

		await setActionAndRender(this, [{
			type: "incident_link_problem",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.linked_to_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for incident link problem");

		await setActionAndRender(this, [{
			type: "incident_detach_problem",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.detached_from_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for incident detach problem");

		await setActionAndRender(this, [{
			type: "change_link_release",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.linked_to_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for change link release");

		await setActionAndRender(this, [{
			type: "change_detach_release",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.detached_from_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for change detach release");

		await setActionAndRender(this, [{
			type: "incident_caused_detach",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.detached_from_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for incident caused detach");

		await setActionAndRender(this, [{
			type: "incident_caused_link",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.linked_to_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for incident caused link");

		await setActionAndRender(this, [{
			type: "incident_initiate_detach",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.detached_from_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for incident initiate detach");

		await setActionAndRender(this, [{
			type: "incident_initiate_link",
			content: LINK_DETACH_OBJECT
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.linked_to_problem:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=associations\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"associations\"))) >t:fs.modules.problem:()</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for incident initiate link");

		await setActionAndRender(this, [{
			type: "project_link_change"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.linked_to_project:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for project link change");

		await setActionAndRender(this, [{
			type: "project_detach_change"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.change.detached_from_project:(\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for project detach change");

		await setActionAndRender(this, [{
			type: "task_new",
			content: {
					parent_id: 1,
					comment_id: 9820,
					parent_type: "Itil::Change",
					comment_type: "task",
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.new:(\"itil_comment_path\":\"<a href=\"/a/changes/3?current_tab=tasks\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/changes/3\" data-ember-transition=(\"name\":\"changes.show.index\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for new task change");

	});

	test('it translates Itil::Problem activity payload', async function(assert) {

		this.set('payload', {
			...this.payload,
			object_type: "Itil::Problem",
			title: "Test title",
			actions: [{
				type: "new_change"
			}]
		});
		await render(hbs`{{get-activity-translation-string this.payload this.enabledFeatures}}`);
		assert.dom(this.element).hasTextContaining("t:fs.activities.problem.new:(\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for new problem");

		await setActionAndRender(this, [{
			type: "task_assigned_nobody",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.assigned_to_nobody:(\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task assigned to nobody");

		await setActionAndRender(this, [{
			type: "task_assigned",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1",
					responder: {
						id: 1,
						data: "Support"
					}
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.assigned:(\"data\":\"<a href=\"/users/1\" data-pjax=\"#body-container\">Support</a>\",\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task assigned");

		await setActionAndRender(this, [{
			type: "task_reassigned",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1",
					responder: {
						id: 1,
						data: "Support"
					}
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.reassigned:(\"data\":\"<a href=\"/users/1\" data-pjax=\"#body-container\">Support</a>\",\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task reassigned");

		await setActionAndRender(this, [{
			type: "task_restored",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.restored:(\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task restored");

		await setActionAndRender(this, [{
			type: "task_deleted",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.deleted:(\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task deleted");

		await setActionAndRender(this, [{
			type: "task_due_date_change",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1",
					due_date: "Wed, 22 May, 2024 12:53 PM"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.due_date_change:(\"data\":\"<b>Wed, 22 May, 2024 12:53 PM</b>\",\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task due date change");

		await setActionAndRender(this, [{
			type: "task_new",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.new:(\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for problem new task");

		await setActionAndRender(this, [{
			type: "task_status_change",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1",
					status_name: "Test Status"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.status_change:(\"data\":\"<b>Test Status</b>\",\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task status change");

		await setActionAndRender(this, [{
			type: "task_planned_start_date_change",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1",
					planned_start_date: null
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.planned_start_date_change_none:(\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task planned start date change to none");

		await setActionAndRender(this, [{
			type: "task_planned_start_date_change",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1",
					planned_start_date: "Wed, 22 May, 2024 12:53 PM"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.planned_start_date_change:(\"data\":\"<b>Wed, 22 May, 2024 12:53 PM</b>\",\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task planned start date change");

		await setActionAndRender(this, [{
			type: "task_planned_end_date_change",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1",
					planned_end_date: null
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.planned_end_date_change_none:(\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task planned end date change to none");

		await setActionAndRender(this, [{
			type: "task_planned_end_date_change",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1",
					planned_end_date: "Wed, 22 May, 2024 12:53 PM"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.planned_end_date_change:(\"data\":\"<b>Wed, 22 May, 2024 12:53 PM</b>\",\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task planned end date change");

		await setActionAndRender(this, [{
			type: "task_planned_effort_change",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1",
					planned_effort: null
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.planned_effort_change_none:(\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task planned effort change to none");

		await setActionAndRender(this, [{
			type: "task_planned_effort_change",
			content: {
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1",
					planned_effort: 4
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.planned_effort_change:(\"data\":\"<b>4</b>\",\"itil_comment_path\":\"<a href=\"/a/problems/3?current_tab=tasks\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3,\"options\":(\"queryParams\":(\"current_tab\":\"tasks\"))) >Please troubleshoot Email server (ES3) (#TSK-1)</a>\",\"notable_path\":\"<a href=\"/a/problems/3\" data-ember-transition=(\"name\":\"problems.show\",\"models\":3) >Test title</a>\")", "It correctly generates activity translation string for task planned effort change");
	});

	test('it translates Itil::Release activity payload', async function(assert) {

		this.set('payload', {
			...this.payload,
			object_type: "Itil::Release",
			title: "Test title",
			actions: [{
				type: "new_change"
			}]
		});
		await render(hbs`{{get-activity-translation-string this.payload this.enabledFeatures}}`);
		assert.dom(this.element).hasTextContaining("t:fs.activities.release.new:(\"notable_path\":\"<a href=\"/itil/releases/3\" data-pjax=\"#body-container\">Test title</a>\")", "It correctly generates activity translation string for new release");

		await setActionAndRender(this, [{
			type: "task_new",
			content: {
					parent_id: 1,
					comment_id: 9820,
					parent_type: "Itil::Release",
					comment_type: "task",
					task_name: "Please troubleshoot Email server (ES3)",
					task_id: "TSK-1"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.task.new:(\"itil_comment_path\":\"<b>Please troubleshoot Email server (ES3) (#TSK-1)</b>\",\"notable_path\":\"<a href=\"/itil/releases/3\" data-pjax=\"#body-container\">Test title</a>\")", "It correctly generates activity translation string for new release task");

	});

	test('it translates Cmdb::ConfigItem activity payload', async function(assert) {
		this.set('payload', {
			...this.payload,
			object_type: "Cmdb::ConfigItem",
			title: "Test Cmdb::ConfigItem Title",
			actions: [{
				type: "new_item",
				content: {
					path: "/cmdb/items/3",
					title: "Logitech Mouse (#Asset-3)"
				}
			}]
		});
		await render(hbs`{{get-activity-translation-string this.payload this.enabledFeatures}}`);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.new:(\"ci\":\"asset\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for new config item");

		await setActionAndRender(this, [{
			type: "deleted",
			content: { name: "Mouse" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.deleted:(\"data\":\"'Mouse'\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for deleted config item");

		await setActionAndRender(this, [{
			type: "location_assigned",
			content: { location: null }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.location_assigned_to_none:(\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item location assigned to none");

		await setActionAndRender(this, [{
			type: "location_assigned",
			content: { location: "Chennai" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.location_assigned:(\"data\":\"<b>Chennai</b>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item location assigned");

		await setActionAndRender(this, [{
			type: "location_reassigned",
			content: { location: "Chennai" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.location_reassigned:(\"data\":\"<b>Chennai</b>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item location reassigned");

		await setActionAndRender(this, [{
			type: "department_assigned",
			content: { department: null, msp_enabled: true }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.department_assigned_to_none_msp:(\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item department assigned to none msp");

		await setActionAndRender(this, [{
			type: "department_assigned",
			content: { department: null, msp_enabled: false }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.department_assigned_to_none:(\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item department assigned to none");

		await setActionAndRender(this, [{
			type: "department_assigned",
			content: {
				department: { name: "IT", id: 1 }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.department_assigned:(\"data\":\"<a href=\"/groups/1\" data-pjax=\"#body-container\">IT</a>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item department assigned");

		await setActionAndRender(this, [{
			type: "department_reassigned",
			content: {
				department: { name: "IT", id: 1 }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.department_reassigned:(\"data\":\"<a href=\"/groups/1\" data-pjax=\"#body-container\">IT</a>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item department reassigned");

		await setActionAndRender(this, [{
			type: "group_assigned",
			content: { group: null }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.group_assigned_to_none:(\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item group assigned to none");

		await setActionAndRender(this, [{
			type: "group_assigned",
			content: {
				group: { id: 1, name: "Test Group" }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.group_assigned:(\"data\":\"<a href=\"/groups/1/edit\" data-pjax=\"#body-container\">Test Group</a>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item group assigned");

		await setActionAndRender(this, [{
			type: "user_assigned",
			content: {
				responder: { id: null }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.user_assigned_to_none:(\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item user assigned to none");

		await setActionAndRender(this, [{
			type: "user_assigned",
			content: {
				responder: {
					id: 111523,
					data: "Andrea",
					reassigned: true
				}
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.user_reassigned:(\"data\":\"<a href=\"/users/111523\" data-pjax=\"#body-container\">Andrea</a>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item user reassigned");

		await setActionAndRender(this, [{
			type: "user_assigned",
			content: {
				responder: {
					id: 111523,
					data: "Andrea",
					reassigned: false
				}
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.user_assigned:(\"data\":\"<a href=\"/users/111523\" data-pjax=\"#body-container\">Andrea</a>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item user assigned");

		await setActionAndRender(this, [{
			type: "new_relationship",
			content: {
				relationship: "Test Relationship",
				assoc_model_name: "Test Model Name"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.new_relationship_with_type:(\"data\":\"<b>Test Relationship Test Model Name</b>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item new relationship with type");

		await setActionAndRender(this, [{
			type: "new_relationship",
			content: {
				relationship: "Test Relationship",
				assoc_model_name: "Test Model Name",
				assoc_model_type: "agent"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.new_relationship_with_type:(\"assoc_model_type\":\"t:fs.activities.config_item.relationship.agent:()\",\"data\":\"<b>Test Relationship Test Model Name</b>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item new relationship with type agent");

		await setActionAndRender(this, [{
			type: "new_relationship",
			content: { relationship: "Test Relationship" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.new_relationship:(\"data\":\"<b>'Test Relationship</b>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item new relationship");

		await setActionAndRender(this, [{
			type: "relationship_deleted",
			content: {
				relationship: "Test Relationship",
				assoc_model_name: "Test Model Name"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.relationship_deleted_with_type:(\"data\":\"<b>Test Relationship Test Model Name</b>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item relationship deleted with type");

		await setActionAndRender(this, [{
			type: "relationship_deleted",
			content: {
				relationship: "Test Relationship",
				assoc_model_name: "Test Model Name",
				assoc_model_type: "agent"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.relationship_deleted_with_type:(\"assoc_model_type\":\"t:fs.activities.config_item.relationship.agent:()\",\"data\":\"<b>Test Relationship Test Model Name</b>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item relationship deleted with type");

		await setActionAndRender(this, [{
			type: "relationship_deleted",
			content: { relationship: "Test Relationship" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.relationship_deleted:(\"data\":\"<b>'Test Relationship</b>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item relationship deleted");

		await setActionAndRender(this, [{
			type: "impact_changed",
			content: { business_impact: "Test Impact" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.impact_changed:(\"data\":\"<b>Test Impact</b>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item impact changed");

		await setActionAndRender(this, [{
			type: "state_changed",
			content: { asset_state: "Test State" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.state_changed:(\"data\":\"<b>Test State</b>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item state changed");

		await setActionAndRender(this, [{
			type: "ci_dissociated",
			content: {
				ci_path: { display_id: 1, name: "Test CI Path" }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.ci_dissociated:(\"ci\":\"<a href=\"/cmdb/items/1\" data-pjax=\"#body-container\">Test CI Path</a>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>\")", "It correctly generates activity translation string for config item ci dissociated");

		await setActionAndRender(this, [{
			type: "ci_associated",
			content: {
				ci_path: { display_id: 1, name: "Test CI Path" }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.ci_associated:(\"ci\":\"<a href=\"/cmdb/items/1\" data-pjax=\"#body-container\">'Test CI Path</a>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>'\")", "It correctly generates activity translation string for config item ci associated");

		await setActionAndRender(this, [{
			type: "association_deleted",
			content: {
				ci_path: { display_id: 1, name: "Test CI Path" }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.config_item.ci_association_deleted:(\"ci\":\"<a href=\"/cmdb/items/1\" data-pjax=\"#body-container\">'Test CI Path</a>\",\"notable_path\":\"<a href=\"/cmdb/items/3\" data-pjax=\"#body-container\">Test Cmdb::ConfigItem Title</a>'\")", "It correctly generates activity translation string for config item ci association deleted");

	});

	test('it translates Cmdb::Contract activity payload', async function(assert) {
		this.set('payload', {
			...this.payload,
			object_type: "Cmdb::Contract",
			title: "Test Cmdb::Contract Title",
			actions: [{
				type: "active_delegatee",
				content: { type: "Test Type", delegator_name: "Test Delegator" }
			}]
		});
		await render(hbs`{{get-activity-translation-string this.payload this.enabledFeatures}}`);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.active_delegatee:(\"delegator_name\":\"Test Delegator\",\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\",\"type\":\"Test Type\")", "It correctly generates activity translation string for contract active delegatee");

		await setActionAndRender(this, [{
			type: "active",
			content: { type: "Test Type" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.active:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\",\"type\":\"Test Type\")", "It correctly generates activity translation string for contract active");

		await setActionAndRender(this, [{
			type: "approved_delegatee",
			content: { type: "Test Type", delegator_name: "Test Delegator" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.approved_delegatee:(\"delegator_name\":\"Test Delegator\",\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\",\"type\":\"Test Type\")", "It correctly generates activity translation string for contract approved delegatee");

		await setActionAndRender(this, [{
			type: "approved_extension"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.approved_extension:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract approved extension");

		await setActionAndRender(this, [{
			type: "approved_renewal"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.approved_renewal:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract approved renewal");

		await setActionAndRender(this, [{
			type: "approved",
			content: { type: "Test Type" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.approved:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\",\"type\":\"Test Type\")", "It correctly generates activity translation string for contract approved");

		await setActionAndRender(this, [{
			type: "cancelled",
			content: { type: "Test Type" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.cancelled:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\",\"type\":\"Test Type\")", "It correctly generates activity translation string for contract cancelled");

		await setActionAndRender(this, [{
			type: "custom_status1"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.custom_status.custom_status1:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract custom_status1");

		await setActionAndRender(this, [{
			type: "custom_status3"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.custom_status.custom_status3:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract custom_status3");

		await setActionAndRender(this, [{
			type: "custom_status4"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.custom_status.custom_status4:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract custom_status4");

		await setActionAndRender(this, [{
			type: "custom_status5"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.custom_status.custom_status5:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract custom_status5");

		await setActionAndRender(this, [{
			type: "decline_esign"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.decline_esign:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract decline esign");

		await setActionAndRender(this, [{
			type: "deleted",
			content: { name: "Test Name" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.deleted:(\"name\":\"'Test Name'\",\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract deleted");

		await setActionAndRender(this, [{
			type: "draft"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.draft:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract draft");

		await setActionAndRender(this, [{
			type: "esigned"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.esigned:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract esigned");

		await setActionAndRender(this, [{
			type: "expired_extension"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.expired_extension:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract expired extension");

		await setActionAndRender(this, [{
			type: "expired_new_item"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.expired_new_item:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract expired new item");

		await setActionAndRender(this, [{
			type: "expired_renewal"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.expired_renewal:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract expired renewal");

		await setActionAndRender(this, [{
			type: "expired",
			content: { type: "Test Type" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.expired:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\",\"type\":\"Test Type\")", "It correctly generates activity translation string for contract expired");

		await setActionAndRender(this, [{
			type: "extension"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.extension:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract extension");

		await setActionAndRender(this, [{
			type: "new_item"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.new_item:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract new item");

		await setActionAndRender(this, [{
			type: "pending_esign"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.pending_esign:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract pending esign");

		await setActionAndRender(this, [{
			type: "pending"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.pending:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract pending");

		await setActionAndRender(this, [{
			type: "rejected_delegatee",
			content: { type: "Test Type", delegator_name: "Test Delegator" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.rejected_delegatee:(\"delegator_name\":\"Test Delegator\",\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\",\"type\":\"Test Type\")", "It correctly generates activity translation string for contract rejected delegatee");

		await setActionAndRender(this, [{
			type: "rejected",
			content: { type: "Test Type" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.rejected:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\",\"type\":\"Test Type\")", "It correctly generates activity translation string for contract rejected");

		await setActionAndRender(this, [{
			type: "renewal"
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.renewal:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\")", "It correctly generates activity translation string for contract renewal");

		await setActionAndRender(this, [{
			type: "status_changed",
			content: { type: "Test Type", status: "Test Status" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.status_changed:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\",\"status\":\"Test Status\",\"type\":\"Test Type\")", "It correctly generates activity translation string for contract status changed");

		await setActionAndRender(this, [{
			type: "status_esign",
			content: { type: "Test Type", status: "Test Status" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.contract.status_changed:(\"notable_path\":\"<a href=\"/cmdb/contracts/3\" data-pjax=\"#body-container\">Test Cmdb::Contract Title</a>\",\"status\":\"Test Status\")", "It correctly generates activity translation string for contract status esign");

	});

	test('it translates Itil::ItTask activity payload', async function(assert) {
		const fixedDate = "April 1, 2024";
		this.set('payload', {
			...this.payload,
			object_type: "Itil::ItTask",
			title: "Test Itil::ItTask Title",
			actions: [{
				type: "task_due_date",
				content: { path: "url/tasks/2", due_date: fixedDate }
			}]
		});
		await render(hbs`{{get-activity-translation-string this.payload this.enabledFeatures}}`);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.due_date:(\"due_date\":\"April 1, 2024\",\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\")", "It correctly generates activity translation string for project task due date");

		await setActionAndRender(this, [{
			type: "task_start_date",
			content: { path: "url/tasks/2", start_date: fixedDate }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.start_date:(\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\",\"start_date\":\"April 1, 2024\")", "It correctly generates activity translation string for project task start date");

		await setActionAndRender(this, [{
			type: "task_file_added",
			content: { path: "url/tasks/2", count: 2, noun: "Test Noun" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.file_added:(\"count\":2,\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\",\"noun\":\"Test Noun\")", "It correctly generates activity translation string for project task file added");

		await setActionAndRender(this, [{
			type: "task_file_removed",
			content: { path: "url/tasks/2", file_name: "Test File" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.file_removed:(\"file_name\":\"Test File\",\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\")", "It correctly generates activity translation string for project task file removed");

		await setActionAndRender(this, [{
			type: "task_comment",
			content: { path: "url/tasks/2" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.new_comment:(\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\")", "It correctly generates activity translation string for project task new comment");

		await setActionAndRender(this, [{
			type: "task_owner",
			content: {
				responder: {
					"id": 111523,
					"data": "Andrea"
				},
				noun: "Test Noun",
				path: "url/tasks/2"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.owner:(\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\",\"noun\":\"Test Noun\",\"user_name\":\"<a href=\"/users/111523\" data-pjax=\"#body-container\">Andrea</a>\")", "It correctly generates activity translation string for project task owner");

		await setActionAndRender(this, [{
			type: "predecessor_add",
			content: { path: "url/tasks/2", task_name: "Test Task" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.predecessor_added:(\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\",\"task_name\":\"<a href=\"url#tasks\" data-pjax=\"#body-container\">Test Task</a>\")", "It correctly generates activity translation string for project task predecessor added");

		await setActionAndRender(this, [{
			type: "predecessor_remove",
			content: { path: "url/tasks/2", task_name: "Test Task" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.predecessor_removed:(\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\",\"task_name\":\"<a href=\"url#tasks\" data-pjax=\"#body-container\">Test Task</a>\")", "It correctly generates activity translation string for project task predecessor removed");

		await setActionAndRender(this, [{
			type: "successor_add",
			content: { path: "url/tasks/2", task_name: "Test Task" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.successor_added:(\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\",\"task_name\":\"<a href=\"url#tasks\" data-pjax=\"#body-container\">Test Task</a>\")", "It correctly generates activity translation string for project task successor added");

		await setActionAndRender(this, [{
			type: "successor_remove",
			content: { path: "url/tasks/2", task_name: "Test Task" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.successor_removed:(\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\",\"task_name\":\"<a href=\"url#tasks\" data-pjax=\"#body-container\">Test Task</a>\")", "It correctly generates activity translation string for project task successor removed");

		await setActionAndRender(this, [{
			type: "task_status",
			content: { path: "url/tasks/2", status_name: "Test Status" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.status:(\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\",\"status_name\":\"Test Status\")", "It correctly generates activity translation string for project task status");

		await setActionAndRender(this, [{
			type: "task_title",
			content: { path: "url/tasks/2" }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.title:(\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\")", "It correctly generates activity translation string for project task title");

		await setActionAndRender(this, [{
			type: "watcher_add",
			content: {
				responder: {
					"id": 111523,
					"data": "Andrea"
				},
				path: "url/tasks/2"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.watcher_added:(\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\",\"user_name\":\"<a href=\"/users/111523\" data-pjax=\"#body-container\">Andrea</a>\")", "It correctly generates activity translation string for project task watcher added");

		await setActionAndRender(this, [{
			type: "watcher_remove",
			content: {
				responder: {
					"id": 111523,
					"data": "Andrea"
				},
				path: "url/tasks/2"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.watcher_removed:(\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\",\"user_name\":\"<a href=\"/users/111523\" data-pjax=\"#body-container\">Andrea</a>\")", "It correctly generates activity translation string for project task watcher removed");

		await setActionAndRender(this, [{
			type: "proj_ts_initial",
			content: {
				path: "url/tasks/2",
				executed_at: fixedDate,
				responder: {
					"id": 111523,
					"data": "Andrea"
				}
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.time_sheets.initial:(\"executed_at\":\"April 1, 2024\",\"notable_path\":\"<a href=\"url\" data-pjax=\"#body-container\">Test Itil::ItTask Title</a>\",\"user_name\":\"<a href=\"/users/111523\" data-pjax=\"#body-container\">Andrea</a>\")", "It correctly generates activity translation string for project task timesheets initial");

		await setActionAndRender(this, [{
			type: "proj_ts_deleted",
			content: {
				path: "url/tasks/2",
				executed_at: fixedDate,
				responder: {
					"id": 111523,
					"data": "Andrea"
				}
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.time_sheets.deleted:(\"executed_at\":\"April 1, 2024\",\"user_name\":\"<a href=\"/users/111523\" data-pjax=\"#body-container\">Andrea</a>\")", "It correctly generates activity translation string for project task timesheets deleted");

		await setActionAndRender(this, [{
			type: "proj_ts_spent",
			content: { path: "url/tasks/2", time_spent: 8 }
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.time_sheets.time_spent:(\"time_spent\":8)", "It correctly generates activity translation string for project task timesheets time spent");

		await setActionAndRender(this, [{
			type: "proj_ts_running",
			content: {
				path: "url/tasks/2",
				executed_at: fixedDate,
				responder: {
					"id": 111523,
					"data": "Andrea"
				}
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.time_sheets.timer_running:(\"executed_at\":\"April 1, 2024\",\"user_name\":\"<a href=\"/users/111523\" data-pjax=\"#body-container\">Andrea</a>\")", "It correctly generates activity translation string for project task timesheets timer running");
	});

	test('it translates Project activity payload', async function(assert) {
		this.set('payload', {
			...this.payload,
			object_type: "Project",
			title: "Test Project Title",
			actions: [{
				type: "clone_project",
				content: {
					path: "url/project",
					project_title: "Test Project"
				}
			}]
		});
		await render(hbs`{{get-activity-translation-string this.payload this.enabledFeatures}}`);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.clone:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\",\"project_title\":\"Test Project\")", "It correctly generates activity translation string for project clone");

		await setActionAndRender(this, [{
			type: "deleted",
			content: {
				path: "url/project"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.deleted:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\")", "It correctly generates activity translation string for project deleted");

		await setActionAndRender(this, [{
			type: "project_end_date_update",
			content: {
				path: "url/project",
				end_date_updated: "21-04"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.end_date:(\"end_date_updated\":\"21-04\",\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\")", "It correctly generates activity translation string for project end date");

		await setActionAndRender(this, [{
			type: "project_start_date_update",
			content: {
				path: "url/project",
				start_date_updated: "21-04"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.start_date:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\",\"start_date_updated\":\"21-04\")", "It correctly generates activity translation string for project start date");

		await setActionAndRender(this, [{
			type: "project_priority_update",
			content: {
				path: "url/project",
				priority_name: "Medium"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.priority:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\",\"priority_name\":\"Medium\")", "It correctly generates activity translation string for project priority");

		await setActionAndRender(this, [{
			type: "project_status_update",
			content: {
				path: "url/project",
				status_name: "Pending"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.status:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\",\"status_name\":\"Pending\")", "It correctly generates activity translation string for project status");

		await setActionAndRender(this, [{
			type: "file_added",
			content: {
				path: "url/project",
				count: 4,
				noun: "Test Noun"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.file_added:(\"count\":4,\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\",\"noun\":\"Test Noun\")", "It correctly generates activity translation string for project file added");

		await setActionAndRender(this, [{
			type: "file_removed",
			content: {
				path: "url/project",
				file_name: "Test File"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.file_removed:(\"file_name\":\"Test File\",\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\")", "It correctly generates activity translation string for project file removed");

		await setActionAndRender(this, [{
			type: "change_link_project",
			content: {
				path: "url/project"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.linked_to_change:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\")", "It correctly generates activity translation string for project linked to change");

		await setActionAndRender(this, [{
			type: "incident_link_project",
			content: {
				path: "url/project"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.linked_to_incident:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\")", "It correctly generates activity translation string for project linked to incident");

		await setActionAndRender(this, [{
			type: "change_detach_project",
			content: {
				path: "url/project"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.detached_from_change:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\")", "It correctly generates activity translation string for project detached from change");

		await setActionAndRender(this, [{
			type: "incident_detach_project",
			content: {
				path: "url/project"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.detached_from_incident:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\")", "It correctly generates activity translation string for project detached from incident");

		await setActionAndRender(this, [{
			type: "member_added",
			content: {
				path: "url/project",
				count: 2,
				noun: "Test Noun"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.member_added:(\"count\":2,\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\",\"noun\":\"Test Noun\")", "It correctly generates activity translation string for project member added");

		await setActionAndRender(this, [{
			type: "member_removed",
			content: {
				path: "url/project",
				responder: { id: 5, data: "Andrea" }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.member_removed:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\",\"user_name\":\"<a href=\"/users/5\" data-pjax=\"#body-container\">Andrea</a>\")", "It correctly generates activity translation string for project member removed");

		await setActionAndRender(this, [{
			type: "new_project",
			content: {
				path: "url/project"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.new:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\")", "It correctly generates activity translation string for new project");

		await setActionAndRender(this, [{
			type: "project_owner",
			content: {
				path: "url/project",
				responder: { id: 5, data: "Andrea" }
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.owner:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\",\"user_name\":\"<a href=\"/users/5\" data-pjax=\"#body-container\">Andrea</a>\")", "It correctly generates activity translation string for project owner");

		await setActionAndRender(this, [{
			type: "restored",
			content: {
				path: "url/project"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.restored:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\")", "It correctly generates activity translation string for project restored");

		await setActionAndRender(this, [{
			type: "project_title",
			content: {
				path: "url/project"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.title:(\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\")", "It correctly generates activity translation string for project title");

		await setActionAndRender(this, [{
			type: "task_initial",
			content: {
				path: "url/project",
				type: "Test Type",
				task_name: "Test Task",
				mod: "Test Mod"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.initial:(\"mod\":\"Test Mod\",\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\",\"task_name\":\"'Test Task'\",\"type\":\"Test Type\")", "It correctly generates activity translation string for project task initial");

		await setActionAndRender(this, [{
			type: "task_deleted",
			content: {
				path: "url/project",
				type: "Test Type",
				task_name: "Test Task",
				mod: "Test Mod"
			}
		}]);
		assert.dom(this.element).hasTextContaining("t:fs.activities.project.task.deleted:(\"mod\":\"Test Mod\",\"notable_path\":\"<a href=\"url/project\" data-pjax=\"#body-container\">Test Project Title</a>\",\"task_name\":\"'Test Task'\",\"type\":\"Test Type\")", "It correctly generates activity translation string for project task deleted");
	});

});

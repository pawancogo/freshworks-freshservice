import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

// Constants
const STATUS = { 2: 'Open', 3: 'Pending', 4: 'Resolved', 'Closed': 5, /* custom statuses ... */ };
const PRIORITY = { 1: 'Low', 2: 'Medium', 3: 'High', 4: 'Urgent' };
const URGENCY_IMPACT = { 1: 'Low', 2: 'Medium', 3: 'High' };
const SOURCE = {
	1: 'Email',
	2: 'Portal',
	3: 'Phone',
	4: 'Chat',
	5: 'Feedback Widget',
	6: 'Yammer',
	7: 'AWS CloudWatch',
	8: 'PagerDuty',
	9: 'Walk-up',
	10: 'Slack',
	11: 'Chatbot',
	12: 'Workplace',
	13: 'Employee Onboarding',
	14: 'Alerts',
	15: 'MS Teams'
};
const TICKET_SUBJECTS = {
	'Incident': [
		'Where can I find more information about employee health benefits?',
		`What's wrong with my email?`,
		'Issue in laptop Monitor',
		'VPN connection issue',
		'Keyboard not working',
		'Monitor Replacement'
	],
	'Service Request': [
		'Request for Test User : Logitech Wireless Mouse',
		'Request for Test User : Adobe Photoshop CS6',
		'Request for Test User : Password Reset'
	]
};
const TYPES = ['Incident', 'Service Request'];
const TYPE_PREFIXES = {
	'Incident': 'INC-',
	'Service Request': 'SR-',
	'Major Incident': 'MI-'
}
const STATES = ['new', 'overdue', /*... */];
const SR_APPROVAL_STATUSES = ['Requested', 'Not Requested'];

// (contains most of the attrs from `/app/models/ticket.js`)
// (model's actual attrs are underscore-cased and simple getters & traits are camel-cased)
export default Factory.extend({
	id(i) {
		return ++i;
	},
	display_id() {
		return this.id;
	},
	human_display_id() {
		return TYPE_PREFIXES[this.type] + this.display_id;
	},
	type() {
		return faker.random.arrayElement(TYPES);
	},
	subject() {
		return faker.random.arrayElement(TICKET_SUBJECTS[this.type]);
	},
	description() {
		return faker.lorem.sentence();
	},
	description_text() {
		return faker.lorem.sentence();
	},
	state() {
		return faker.random.arrayElement(STATES);
	},
	approval_status() {
		return this.type === 'Service Request' ? faker.random.arrayElement(SR_APPROVAL_STATUSES) : null;
	},
	timer_active_agents() {
		return [];
	},
	is_loaner_service_request(value) {
		// we can explicitly pass the true or false as per requirement
		if(typeof value === 'boolean') return value;
		// to avoid any issue in existing test coverage return undefined by default
		return undefined;
	},

	/************* TRAITS **************/
	// Usage 
	//   - this.server.create('ticket', 'withMarketplaceData'); --> creates 1 ticket with mkp data
	//   - this.server.createList('ticket', 3, 'asSpam', 'asDeleted'); --> creates 3 spam+deleted tickets
	//   - this.server.create('ticket', 3, 'withResponder'); --> creates 1 ticket along with underlying agent relationship object
	withMarketplaceData: trait({
		import_id() { return faker.random.numeric(4, { bannedDigits: ['0'] }); },
		assoc_asset_id() { return faker.random.numeric(4, { bannedDigits: ['0'] }); },
		assoc_change_cause_id() { return faker.random.numeric(4, { bannedDigits: ['0'] }); },
		assoc_change_id() { return faker.random.numeric(4, { bannedDigits: ['0'] }); },
		assoc_problem_id() { return faker.random.numeric(4, { bannedDigits: ['0'] }); },
		responder_name() { return faker.name.fullName(); },
		requester_status_name() { return faker.random.word(); },
		public_url() { return faker.internet.url(); },
		to_email() { },
	}),
	withMajorIncident:trait({
		afterCreate(ticket) {
			ticket.update({
				type: 'Major Incident'
			});
		}
	}),
	withOCSAcknowledgement: trait({
		acknowledged_at() { return faker.date.recent().toISOString();  },
		acknowledged_by_id() { return faker.random.numeric(4, { bannedDigits: ['0'] }); }
	}),
	asSpam: trait({ spam: true }),
	asDeleted: trait({ deleted: true }),
	asArchived: trait({ archived: true }),
	asReadOnly: trait({ isEditable: false }),
	withStatusPageRef: trait({ 
		afterCreate(ticket, server) {
			!ticket.statusPageRef && ticket.update({
				statusPageRef: server.create('status-incident')
			});
		}
	 }),
	withResponder: trait({
		afterCreate(ticket, server) {
			!ticket.responder && ticket.update({
				responder: server.create('agent') //, { firstName: 'Test', lastName: 'Agent' })
			});
		}
	}),
	withRequester: trait({ // (it is never valid to create a ticket without a requester)
		afterCreate(ticket, server) {
			!ticket.requester && ticket.update({
				requester: server.create('requester') //, { firstName: 'Test', lastName: 'Requester' })
			});
		}
	}),
	withRequestedFor: trait({
		afterCreate(ticket, server) {
			!ticket.requested_for && ticket.update({
				requested_for: server.create('requester') //, { firstName: 'Test', lastName: 'Requester' })
			});
		}
	}),
	withDepartment: trait({
		afterCreate(ticket, server) {
			!ticket.department && ticket.update({
				department: server.create('department') //, { name: 'Test Department' })
			});
		}
	}),
	withGroup: trait({
		afterCreate(ticket, server) {
			!ticket.group && ticket.update({
				group: server.create('group') //, { name: 'Test Group' })
			});
		}
	}),
	withProblem: trait({
		afterCreate(ticket, server) {
			!ticket.problem && ticket.update({
				problem: server.create('problem') //, { subject: 'Test Problem' })
			});
		}
	}),
	withChange: trait({
		afterCreate(ticket, server) {
			!ticket.change && ticket.update({
				change: server.create('change') //, { subject: 'Test Change' })
			});
		}
	}),

	withPIR: trait({
		afterCreate(ticket, server) {
			!ticket.postIncidentReport && ticket.update({
				postIncidentReport: server.create('post-incident-report')
			});
		}
	}),
	withSyncWlmEnabled: trait({ sync_wlm: true }),
	withSkills: trait({
		afterCreate(ticket, server) {
			if (!ticket.skill_id) {
				const skill = server.create('skill');
				ticket.update({
					skill_id: skill.id,
					skill: {
						id: skill.id,
						intent: skill.intent,
						entities: skill.entities
					}
				});
			}
		}
	}),
	/************* traits end **************/

	// Some mirage limitation when having belongsTo relationship id declared: https://github.com/miragejs/ember-cli-mirage/issues/1231
	// groupId(i) {
	// 	return i + 1;
	// },
	// departmentId(i) {
	// 	return i + 5;
	// },
	// requesterId(i) {
	// 	return i + 10;
	// },
	// requestedForId(i) {
	// 	return i + 10;
	// },
	// responderId(i) {
	// 	return i + 15;
	// },

	email_config_id(i) {
		return i + 20;
	},
	sla_policy_id(i) {
		return i + 25;
	},
	owner_id(i) {
		return i + 30;
	},
	sync_wlm() {
		return false; // can be overridden using trait as declared above
	},
	status() {
		return +faker.random.arrayElement(Object.keys(STATUS));
	},
	statusName() {
		return STATUS[this.status];
	},
	priority() {
		return +faker.random.arrayElement(Object.keys(PRIORITY));
	},
	priorityName() {
		return PRIORITY[this.priority];
	},
	urgency() {
		return +faker.random.arrayElement(Object.keys(URGENCY_IMPACT));
	},
	urgencyName() {
		return URGENCY_IMPACT[this.urgency];
	},
	impact() {
		return +faker.random.arrayElement(Object.keys(URGENCY_IMPACT));
	},
	impactName() {
		return URGENCY_IMPACT[this.urgency];
	},
	source() {
		return +faker.random.arrayElement(Object.keys(SOURCE));
	},
	sourceName() {
		return SOURCE[this.source];
	},
	approvalStatusName() { return faker.random.word(); },
	meta() {
		return {};
	},
	spam() {
		return false; // can be overridden using trait as declared above
	},
	deleted() {
		return false;  // can be overridden using trait as declared above
	},
	archived() {
		return false;  // can be overridden using trait as declared above
	},
	isEditable(){
		return true; // can be overridden using trait as declared above
	},
	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},
	due_by() {
		return faker.date.future().toISOString();
	},
	fr_due_by() {
		return faker.date.future().toISOString();
	},
	is_escalated() {
		return faker.random.boolean();
	},
	fr_escalated() {
		return faker.random.boolean();
	},
	tags() {
		return [faker.company.bsNoun(), faker.company.bsNoun()];
	},
	custom_fields() {
		return null; // No custom fields for now
	}
});

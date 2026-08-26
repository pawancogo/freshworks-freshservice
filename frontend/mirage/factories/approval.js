import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';
import { APPROVAL_STATUS_AS_ID_NAME, APPROVAL_TYPES_ARRAY } from 'freshservice/constants/common/approvals';

const APPROVAL_TYPES = APPROVAL_TYPES_ARRAY.map(type => ({ 'id': type.id, 'name': type.name }));
const APPROVAL_STATUS = [...APPROVAL_STATUS_AS_ID_NAME];
const NON_ACTIONABLE_STATUS = APPROVAL_STATUS.filter(({ name }) => name !== 'requested');

export default Factory.extend({
	id(i) {
		return ++i;
	},

	article_id() {
		return null;
	},

	created_at() {
		return faker.date.past().toISOString();
	},

	updated_at() {
		return faker.date.future(1, this.created_at).toISOString();
	},

	approval_status() {
		return faker.random.arrayElement(APPROVAL_STATUS);
	},

	delegatee() {
		return null;
	},

	latest_remark() {
		return "";
	},

	type() {
		return faker.random.arrayElement(APPROVAL_TYPES);
	},

	status() {
		return this.approval_status;
	},

	remark() {
		return [];
	},

	level_id() {
		return 1;
	},

	approval_status_level() {
		return 1;
	},

	change_id() {
		return null;
	},

	/************* TRAITS **************/
	// Usage
	//   - this.server.create('approval', 'asRequested'); --> creates 1 approval with approver as current user and in requested stage

	asRequested: trait({
		approval_status() {
			const approvalRequested = APPROVAL_STATUS.find(approval => (approval.name === 'requested'));
			return approvalRequested;
		},

		status() {
			return this.approval_status;
		}
	}),

	asNonActionable: trait({
		approval_status() {
			return faker.random.arrayElement(NON_ACTIONABLE_STATUS);
		},
		
		status() {
			return this.approval_status;
		}
	})
})
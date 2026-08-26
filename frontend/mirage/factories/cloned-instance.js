import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

/**
* Sample invocation for a cloned-instance creation :
* --------------------------------------------------
*		1. this.server.create('cloned-instance', 'asProd');
*			# this will create the Production instance
*
*		2. this.server.create('cloned-instance');
*			# this will create a default instance
*
*		3. this.server.create('cloned-instance', { status: "in_progress" });
*			# this will create a default instance with specific status
*
*		4. this.server.create('cloned-instance', 'asScheduledForDeletion');
*			# this will create a instance with scheduled deletion (to simulate the add-on downgrade scenario)
*/

const prodInstanceID = 1000;

export default Factory.extend({
	id(i) {
		return i;
	},
	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},
	name(i) {
		return `Test instance ${i}`;
	},
	cloned_account(i) {
		return {
			id: i,
			full_domain: `localhost-sandbox-${i}.freshservice.com`
		}
	},

	// Defaults
	description: '',
	clone_type: "test_instance",
	status: "completed",
	source_account_id: prodInstanceID,
	last_sync_at: null,
	created_by: 1,
	deletion_scheduled_at: null,

	// Traits
	asProd: trait({
		name: "localhost (Production)",
		description: "This is your production environment. Exercise caution while syncing changes to production.",
		cloned_account: {
			id: prodInstanceID,
			full_domain: "localhost-prod.freshservice.com"
		}
	}),

	asScheduledForDeletion: trait({
		deletion_scheduled_at: faker.date.future().toISOString()
	})
});

import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import sinon from "sinon";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	setupSinonSandbox, getSinonContext
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import LinkedAssociations from 'freshservice/tests/pages/components/app-components/tcpr-common/linked-associations/index';

const TEST_USER = {
	scoped_privileges: {
		0: ['initiating_change_suggester', 'manage_tickets'],
		1: [],
		2: [],
		3: [],
	},
};

const CHANGE_ID = 1;

module(
	'Integration | Component | app-components/tcpr-common/linked-associations',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentUser(TEST_USER);
			this.store = this.owner.lookup('service:store');

			let workspace = this.server.create('workspace', { id: 2 });

			this.server.createList('ticket', 2, { workspace_id: workspace.id, assoc_change_id: CHANGE_ID });
			this.server.createList('problem', 2, { workspace_id: workspace.id, assoc_change_id: CHANGE_ID });

			const changeMR = this.server.create('change', {
				id: CHANGE_ID,
				subject: 'sample changes',
				description: 'Sample description',
				status: 1,
				associated_incident_count: 2,
				associated_problem_count: 2
			});
			
			this.changeModel = await this.store.findRecord('change', changeMR.id, { include: 'requester' });

			this.sinon = getSinonContext();
			this.onToggleAssociationsLink = sinon.stub();

      this.linkedAssociationModules = ['ticket', 'problem']

			//load agents
			const agentsGroups = this.owner.lookup('service:agents-groups');
			await agentsGroups.taskInstance;
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
      <AppComponents::TcprCommon::LinkedAssociations
        @showModal={{true}}
        @model={{this.changeModel}}
        @toggleModal={{this.onToggleAssociationsLink}}
        @modules={{this.linkedAssociationModules}}
      />`);
		}

		test('it renders', async function (assert) {
			await renderComponent();

			assert.equal(LinkedAssociations.header.title.text, 'sample changes', 'Change title is shown');
			assert.equal(LinkedAssociations.body.tabs.headers.ticket.count.countValue, '2', 'Two tickets count is shown in tab header');
			assert.equal(LinkedAssociations.body.tabs.headers.problem.count.countValue, '2', 'Two problems count is shown in tab header');
		});

		test('Check switching tab works in linked association side modal', async function (assert) {
			await renderComponent();

			await LinkedAssociations.body.tabs.headers.ticket.click();
			assert.ok(LinkedAssociations.body.tabs.content.ticket.isActive, 'Ticket tab is visible after clicking the ticket tab header');

			await LinkedAssociations.body.tabs.headers.problem.click();
			assert.ok(LinkedAssociations.body.tabs.content.problem.isActive, 'Problem tab is visible after clicking the ticket tab header');
		});

		test('Check sidemodal gets close when clicking close button', async function (assert) {
			await renderComponent();

			await LinkedAssociations.footer.close.click();
			assert.ok(this.onToggleAssociationsLink.calledWith(false), 'Linked Associations sidemodal is closed');
		});
	}
);

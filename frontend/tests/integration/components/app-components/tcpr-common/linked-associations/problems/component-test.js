import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import {
	setupSinonSandbox, getSinonContext
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import LinkedProblems from 'freshservice/tests/pages/components/app-components/tcpr-common/linked-associations/problems';

const TEST_USER = {
	scoped_privileges: {
		0: ['initiating_change_suggester', 'manage_problems'],
		1: [],
		2: [],
		3: [],
	},
};

const CHANGE_ID = 1;

module(
	'Integration | Component | app-components/tcpr-common/linked-associations/problems',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			stubCurrentUser(TEST_USER);
			this.store = this.owner.lookup('service:store');

			let workspace = this.server.create('workspace', { id: 2 });

			this.server.createList('problem', 1, { subject: 'test problem', workspace_id: workspace.id, status: 1, status_name: 'Open', assoc_change_id: CHANGE_ID });

			const changeMR = this.server.create('change', {
				id: CHANGE_ID,
				subject: 'sample changes',
				description: 'Sample description',
				status: 1,
				associated_problem_count: 1
			});
			
			this.changeModel = await this.store.findRecord('change', changeMR.id, { include: 'requester' });

			this.sinon = getSinonContext();
			this.onClose = sinon.stub();

			//load agents
			const agentsGroups = this.owner.lookup('service:agents-groups');
			await agentsGroups.taskInstance;
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
		});

		async function renderComponent() {
			await render(hbs`
      <AppComponents::TcprCommon::LinkedAssociations::Problems
        @model={{this.changeModel}}
        @onClose={{this.onClose}}
      />`);
		}

		test('it renders', async function (assert) {
			await renderComponent();

			assert.equal(LinkedProblems.cardsContainer.cards.length, 1, 'One problem is listed in the list');
      assert.equal(LinkedProblems.cardsContainer.cards.objectAt(0).cardInfo.subjectText.text, 'test problem', 'Problem with subject "test problem" is listed in the list');
      assert.equal(LinkedProblems.cardsContainer.cards.objectAt(0).cardStats.statusValue.text, 'Open', 'Problem with status "Open" is listed in the list');
		});
	}
);
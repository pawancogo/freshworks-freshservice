import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

// setup inclusion
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupRenderingTest } from 'ember-qunit';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';


import approvals from 'freshservice/tests/pages/components/module-agent-approval/approvals';

async function renderComponent() {
	await render(hbs`<ModuleAgentApproval::List />`);
}

module('Integration | Component | module-agent-approval | list', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.server.createList('agent-approval', 10);
	});

	test('checking the default approval title', async function (assert) {
		await render(hbs`<ModuleAgentApproval::List />`);
		assert.equal(approvals.allApprovals, this.intl.t('fs.approvals.approvalTypes.all'));
	});

	test('on click of historic tab change, ', async function(assert) {
		const router = this.owner.lookup("router:main");
		router.location = {
			concreteImplementation : {
				location : {
					hash: '#historical_approvals'
				}
			},
			onUpdateURL : () => {}
		}
		router.setupRouter();
		await renderComponent();
		await approvals.historicApproval();
		assert.ok(approvals.checkActiveClass)
	})
})

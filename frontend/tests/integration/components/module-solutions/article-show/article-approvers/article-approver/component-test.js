import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';

const MOCK_DATA = {
	requested: {
		memberName: "Test Agent",
		approvalStatus: { id: 0, name: "requested" },
	},
	rejected: {
		memberName: "Test Agent",
		approvalStatus: { id: 2, name: "rejected" }
	},
	approved: {
		memberName: "Test Agent",
		approvalStatus: { id: 1, name: "approved" }
	},
	peer_responded: {
		memberName: "Test Agent",
		approvalStatus: { id: 5, name: "peer_responded" }
	}
};

module('Integration | Component | module-solutions/article-show/article-approvers/article-approver', function(hooks) {
	setupRenderingTest(hooks);

	test('Should render the requested approver state', async function(assert) {
		this.set('approver', MOCK_DATA.requested);

		await render(hbs`<ModuleSolutions::ArticleShow::ArticleApprovers::ArticleApprover @approver={{approver}}/>`);

		assert.dom('.article-approval-status').hasAttribute('data-approval-status', 'requested');
	});

	test('Should render the rejected approver state', async function(assert) {
		this.set('approver', MOCK_DATA.rejected);

		await render(hbs`<ModuleSolutions::ArticleShow::ArticleApprovers::ArticleApprover @approver={{approver}}/>`);

		assert.dom('.article-approval-status').hasAttribute('data-approval-status', 'rejected');
	});

	test('Should render the approved approver state', async function(assert) {
		this.set('approver', MOCK_DATA.approved);

		await render(hbs`<ModuleSolutions::ArticleShow::ArticleApprovers::ArticleApprover @approver={{approver}}/>`);

		assert.dom('.article-approval-status').hasAttribute('data-approval-status', 'approved');
	});

	test('Should render the peer_responded approver state', async function(assert) {
		this.set('approver', MOCK_DATA.peer_responded);

		await render(hbs`<ModuleSolutions::ArticleShow::ArticleApprovers::ArticleApprover @approver={{approver}}/>`);

		assert.dom('.article-approval-status').hasAttribute('data-approval-status', 'peer_responded');
	});

});

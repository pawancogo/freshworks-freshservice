import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click, fillIn } from '@ember/test-helpers';
import { set } from '@ember/object';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { UNASSIGNED_KNOWLEDGE_CUE } from 'freshservice/mirage/fixtures/unassigned-knowledge-cue';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import Insights from 'freshservice/tests/pages/components/module-solutions/insights';
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import {
	VIEWS
} from 'freshservice/constants/knowledge-insights';

async function renderComponent() {
	await render(hbs`
		<ModuleSolutions::Insights::KnowledgeCues::Cue::ResolveCue
			@modalOptions = {{this.modalProperties}}
			@cueModel     = {{this.model}}
			@cue          = {{this.cue_response}}
		/>`
	);
}

const TEST_ESM_ACCOUNT = {
	isMultiWorkspaceMode: true
};

module('Integration | Component | module-solutions/insights/knowledge-cues/cue/resolve-cue/component', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupFroalaEditor(hooks);

	hooks.beforeEach(async function() {
		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'sinon', getSinonContext());
		this.router= this.owner.lookup('service:router');

		set(this, 'modalProperties', {
			open: true,
			title: "fs.solutions.insights.cues.resolve_cue.assign_agent",
			subTitle: "fs.solutions.insights.cues.resolve_cue.assign_agent_desc",
			action: "assign_agent"
		});

		set(this, 'model', { isAssigned: false, knowledge_cue: UNASSIGNED_KNOWLEDGE_CUE.knowledge_cue });
		set(this, 'cue_response', UNASSIGNED_KNOWLEDGE_CUE.knowledge_cue);
	});

	test('Multiworkspace mode is enabled and workspace options are listed', async function(assert) {
		const handler = this.sinon.stub();
		this.server.post('/api/_/solutions/kbase_insights/cues/1934/assign', handler);
		const successFlash = spyFlashMessage('success');
		this.sinon.stub(this.router, 'transitionTo');

		stubCurrentAccount(TEST_ESM_ACCOUNT);
		await this.store.findAll('workspace');
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));

		await renderComponent();
		assert.equal(Insights.assignAgentTitle, this.intl.t(this.modalProperties.title));
		assert.equal(Insights.subtext, this.intl.t(this.modalProperties.subTitle));

		assert.ok(Insights.assign_agent.workspaceSelection.exists, 'Workspace selection is shown');
		await clickTrigger(Insights.assign_agent.workspaceSelection.scope);
		assert.equal(Insights.assign_agent.workspaceSelection.list.length, 7, 'Workspaces are listed');
		await FormFields.selectSingleByClassName(Insights.assign_agent.workspaceSelection.scope, '0');
		assert.equal(Insights.assign_agent.workspaceSelection.selectedItemWsName, 'HR Admin');

		await clickTrigger(Insights.assign_agent.groupSelection.scope);
		assert.equal(Insights.assign_agent.groupSelection.list.length, 1, '1 group related to the selected workspace is listed');
		await FormFields.selectSingleByClassName(Insights.assign_agent.groupSelection.scope, '1');
		assert.equal(Insights.assign_agent.groupSelection.selectedItem, 'Capacity Management Team');

		await clickTrigger(Insights.assign_agent.agentSelection.scope);
		assert.equal(Insights.assign_agent.agentSelection.list.length, 4, '4 agents related to the selected workspace and group is listed');
		await FormFields.selectSingleByClassName(Insights.assign_agent.agentSelection.scope, '0');
		assert.equal(Insights.assign_agent.agentSelection.selectedItem, 'Agent One');

		await Insights.fillDescription('Please check and resolve');

		await Insights.assignBtn.click();
		assert.ok(successFlash.calledOnce, 'Success flash message is shown');
		assert.ok(this.router.transitionTo.calledWith('solutions.index.insights'), 'Transition to insights page is called');
	});

	test('Multiworkspace mode is enabled and workspace options are listed and agent is selected first', async function(assert) {
		const handler = this.sinon.stub();
		this.server.post('/api/_/solutions/kbase_insights/cues/1934/assign', handler);
		const successFlash = spyFlashMessage('success');
		this.sinon.stub(this.router, 'transitionTo');

		stubCurrentAccount(TEST_ESM_ACCOUNT);
		await this.store.findAll('workspace');
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));

		await renderComponent();
		assert.equal(Insights.assignAgentTitle, this.intl.t(this.modalProperties.title));
		assert.equal(Insights.subtext, this.intl.t(this.modalProperties.subTitle));

		assert.ok(Insights.assign_agent.workspaceSelection.exists, 'Workspace selection is shown');
		await clickTrigger(Insights.assign_agent.workspaceSelection.scope);
		assert.equal(Insights.assign_agent.workspaceSelection.list.length, 7, 'Workspaces are listed');
		await FormFields.selectSingleByClassName(Insights.assign_agent.workspaceSelection.scope, '0');
		assert.equal(Insights.assign_agent.workspaceSelection.selectedItemWsName, 'HR Admin');

		await clickTrigger(Insights.assign_agent.agentSelection.scope);
		assert.equal(Insights.assign_agent.agentSelection.list.length, 3, '3 agents related to the selected workspace and group is listed');
		await FormFields.selectSingleByClassName(Insights.assign_agent.agentSelection.scope, '0');
		assert.equal(Insights.assign_agent.agentSelection.selectedItem, 'Agent One');

		await clickTrigger(Insights.assign_agent.groupSelection.scope);
		assert.equal(Insights.assign_agent.groupSelection.list.length, 1, '1 group related to the selected workspace is listed');
		await FormFields.selectSingleByClassName(Insights.assign_agent.groupSelection.scope, '1');
		assert.equal(Insights.assign_agent.groupSelection.selectedItem, 'Capacity Management Team');

		await Insights.fillDescription('Please check and resolve');

		await Insights.assignBtn.click();
		assert.ok(successFlash.calledOnce, 'Success flash message is shown');
		assert.ok(this.router.transitionTo.calledWith('solutions.index.insights'), 'Transition to insights page is called');
	});

	test('Should render solutions article when conditions are met and submit', async function(assert) {
		set(this, 'modalProperties', {
			open: true,
			title: "fs.solutions.insights.cues.resolve_cue.assign_agent",
			subTitle: "fs.solutions.insights.cues.resolve_cue.assign_agent_desc",
			action: "solution_article"
		});
		set(this, 'cue_response', UNASSIGNED_KNOWLEDGE_CUE.knowledge_cue);

		this.server.put('/api/_/solutions/articles/1', () => new Response(200, {}, {}));

		this.sinon.stub(this.router, 'transitionTo');

		await renderComponent();

		set(this, 'showArticleKeywords', false)

		assert.ok(Insights.solution_article.article.exists);

		await fillIn(Insights.solution_article.articleInput.scope, '');
		assert.ok(Insights.solution_article.emptyStateVisible);

		await fillIn(Insights.solution_article.articleInput.scope, 'test');
		assert.ok(Insights.solution_article.articleList.exists);

		assert.equal(Insights.solution_article.sectionKeyword.length, 2);
		assert.equal(Insights.solution_article.articleTitle.length, 2);
		await Insights.solution_article.addKeywords.click();
		
		await click('[data-test-id="cue-article-submit"]');
		assert.ok(this.router.transitionTo.calledWith('solutions.index.insights'), 'submit is successful and routed to insights page');
	});

	test('Should render solutions article when conditions are met and close when clicked on close', async function(assert) {
		set(this, 'modalProperties', {
			open: true,
			title: "fs.solutions.insights.cues.resolve_cue.assign_agent",
			subTitle: "fs.solutions.insights.cues.resolve_cue.assign_agent_desc",
			action: "solution_article"
		});
		set(this, 'cue_response', UNASSIGNED_KNOWLEDGE_CUE.knowledge_cue);

		await renderComponent();

		set(this, 'showArticleKeywords', false)

		await fillIn(Insights.solution_article.articleInput.scope, 'test');
		await Insights.solution_article.addKeywords.click();
		await Insights.solution_article.modalCloseBtn.click();
		assert.notOk(Insights.solution_article.resolveCueModal.exists, 'Modal is closed');
	});

	test('Should display resolve cue warning and it closes when clicked on close', async function(assert) {
		set(this, 'modalProperties', {
			open: true,
			title: "fs.solutions.insights.cues.resolve_cue.assign_agent",
			subTitle: "fs.solutions.insights.cues.resolve_cue.assign_agent_desc",
			action: "solution_article"
		});
		set(this, 'cue_response', UNASSIGNED_KNOWLEDGE_CUE.knowledge_cue);

		await renderComponent();

		set(this, 'showArticleKeywords', false)

		assert.ok(Insights.solution_article.article.exists);

		await fillIn(Insights.solution_article.articleInput.scope, 'test');
		assert.ok(Insights.solution_article.resolveCueWarningBtn.exists);

		await Insights.solution_article.resolveCueWarningBtn.click();

		assert.notOk(Insights.solution_article.resolveCueWarning.exists, 'Warning modal is closed');
	})
});

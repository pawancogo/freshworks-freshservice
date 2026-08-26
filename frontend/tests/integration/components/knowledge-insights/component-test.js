import { module, test, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { tick } from 'freshservice/tests/lib/utils';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import KbaseInsights from 'freshservice/tests/pages/components/knowledge-insights/insights';
import SolutionsInsights from 'freshservice/tests/pages/components/module-solutions/insights';
import agentGroups from 'freshservice/mirage/fixtures/agents_groups';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { htmlSafe } from '@ember/template';

module('Integration | Component | knowledge-insights', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'sinon', getSinonContext());
		this.server.createList('suggested-cue', 10);
		this.server.createList('assigned-cue', 10);
		stubRouter();
		//eslint-disable-next-line
		this.router = this.owner.lookup('router:main');
		this.router.currentRoute = {
			queryParams: {}
		}
	});

	test('it renders the dropdown and interacts correctly', async function(assert) {
		await render(hbs`<ModuleKnowledgeInsights />`);

		assert.ok(KbaseInsights.dropdown.isVisible, 'Dropdown container is rendered');
		assert.ok(KbaseInsights.dropdown.trigger.isVisible, 'Dropdown trigger is visible');
		
		await KbaseInsights.dropdown.trigger.click();
		
		assert.ok(KbaseInsights.dropdown.assignedItem.isVisible, 'Assigned dropdown item is visible');
		assert.ok(KbaseInsights.dropdown.unassignedItem.isVisible, 'Unassigned dropdown item is visible');
	});

	test('clicking on assigned should change the view', async function(assert) {
		await render(hbs`<ModuleKnowledgeInsights />`);

		assert.ok(KbaseInsights.dropdown.isVisible, 'Dropdown container is rendered');
		assert.ok(KbaseInsights.dropdown.trigger.isVisible, 'Dropdown trigger is visible');
		
		await KbaseInsights.dropdown.trigger.click();
		await KbaseInsights.dropdown.assignedItem.click();
		
		assert.strictEqual(
			KbaseInsights.selectedView.text,
			this.intl.t('fs.knowledge_insights.cues.assigned') + ' (5)',
			'Selected view text is correct'
		);
	});

	test('it displays the correct selected view text', async function(assert) {
		await render(hbs`<ModuleKnowledgeInsights />`);

		assert.strictEqual(
			KbaseInsights.selectedView.text,
			this.intl.t('fs.knowledge_insights.cues.unassigned') + ' (5)',
			'Selected view text is correct'
		);
	});

	test('it shows the help text and learn more link', async function(assert) {
		await render(hbs`<ModuleKnowledgeInsights />`);

		assert.ok(KbaseInsights.dropdown.helpText.isVisible, 'Help text is visible');
		assert.strictEqual(
			KbaseInsights.dropdown.helpText.text,
			this.intl.t('fs.knowledge_insights.info') + ' ' + this.intl.t('fs.common.learn_more'),
			'Help text is correct'
		);
	});

	test('it opens linked ticket modal when Insights is clicked', async function(assert) {
		await render(hbs`<ModuleKnowledgeInsights />`);
		
		this.server.createList('cue-detail', 10);
		await KbaseInsights.table.cueLink.click();

		assert.ok(KbaseInsights.cueDetailsModal.isVisible, 'Cue details modal is visible');
		assert.ok(KbaseInsights.upvote.isVisible, 'Upvote button is visible');
	});

	test('it opens feedback modal when upvote or downvote is clicked', async function(assert) {
		await render(hbs`<ModuleKnowledgeInsights />`);

		this.server.createList('cue-detail', 10);

		await KbaseInsights.table.cueLink.click();
		assert.ok(KbaseInsights.upvote.isVisible, 'Upvote button is visible');

		await KbaseInsights.upvote.click();
		assert.ok(KbaseInsights.cueHelpfulModal.isVisible, 'Cue helpful modal is visible');
	});

	test('it submits feedback when clicked on submit and success notification is displayed', async function(assert) {
		let successFlash = spyFlashMessage('success');
		await render(hbs`<ModuleKnowledgeInsights/>`)
		
		this.server.createList('cue-detail', 10);

		await KbaseInsights.dropdown.trigger.click();
		await KbaseInsights.dropdown.assignedItem.click();
		await KbaseInsights.table.cueLink.click(); 
		await KbaseInsights.upvote.click();
		
		await KbaseInsights.submitFeedback.click();
		assert.ok(successFlash.called);
	});

	test('it closes the feedback modal when close button or outside of the modal is clicked', async function(assert) {
		await render(hbs`<ModuleKnowledgeInsights />`);
		
		this.server.createList('cue-detail', 10);
		await KbaseInsights.table.cueLink.click();
		await KbaseInsights.modalClose.click();

		assert.notOk(KbaseInsights.cueDetailsModal.isVisible, 'Cue details modal is not visible');
	});

	skip('it completes the assign to agent flow and view is changed to assigned', async function(assert) {
		const handler = this.sinon.stub();
		this.server.post('/api/_/solutions/kbase_insights/cues/100/assign', handler);

		await this.store.findAll('workspace');
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));

		await render(hbs`<ModuleKnowledgeInsights />`);
		
		this.set('selectedCueDetails', this.server.create('cue-detail'));
		await KbaseInsights.table.assignToAgentBtn.click();
		await tick(500);
		assert.equal(KbaseInsights.assignToAgentModal.createAndViewInsightBtn.attribute, 'false', 'buttons are not editable')

		assert.ok(KbaseInsights.assignToAgentModal.isVisible, 'Cue details modal is visible');
		
		// Wait for the article insight button to be rendered in the DOM
		await waitFor('.resolve-cue-modal .article-insight-btn');
		
		assert.equal(KbaseInsights.assignToAgentModal.createAndViewInsightBtn.attribute, 'false', 'buttons are not editable');
		await clickTrigger(SolutionsInsights.assign_agent.agentSelection.scope);
		await FormFields.selectSingleByClassName(SolutionsInsights.assign_agent.agentSelection.scope, '0');
		await clickTrigger(SolutionsInsights.assign_agent.groupSelection.scope);
		await FormFields.selectSingleByClassName(SolutionsInsights.assign_agent.groupSelection.scope, '1');
		await KbaseInsights.assignToAgentModal.assignToAgentBtn.click();

		assert.strictEqual(
			KbaseInsights.selectedView.text,
			this.intl.t('fs.knowledge_insights.cues.assigned') + ' (5)',
			'Selected view text is correct'
		);
	});

	test('it should open the assigned cue modal', async function(assert) {
		const handler = this.sinon.stub();
		this.router.currentRoute.queryParams = {
			showCueDetails: true,
			cueId: '100'
        };
		this.server.post('/api/_/solutions/kbase_insights/cues/100/assign=true', handler);

		await this.store.findAll('workspace');
		this.store.pushPayload({...agentGroups});
		this.set('agentGroups', this.owner.lookup('service:agents-groups'));

		await render(hbs`<ModuleKnowledgeInsights />`);
		assert.ok(KbaseInsights.selectedView.isVisible, 'Selected view is visible');
	});
	test('it shows "analyzing" message when training_status is in_progress and no cues', async function(assert) {

		this.server.get('api/_/solutions/kbase_insights/cues/suggested', (schema) => {
			return { suggested_cues: schema.db.suggestedCues, refresh_date: new Date(), meta_information: { total_items: 5, training_status: 'in_progress' } };
		});
		this.server.db.suggestedCues.remove();
		this.server.db.assignedCues.remove();

		this.setProperties({
		learnMoreLink: 'https://support.freshservice.com/support/solutions/articles/50000003780-knowledge-insights-'
		});
		const inProgressMsg = htmlSafe(this.intl.t('fs.knowledge_insights.analyzing_service_desk_description', { learnMoreLink: this.learnMoreLink }))

		await render(hbs`<ModuleKnowledgeInsights/>`);

		assert.ok(KbaseInsights.emptyState.isVisible, 'Empty state is visible for success status');
		assert.ok(
		KbaseInsights.emptyState.message.text.includes(inProgressMsg),
		'Correct message is shown for training_status: success'
		);
	});


	test('it shows "not enough data" message when training_status is success and no cues or if there is any failure.', async function(assert) {
		this.server.get('api/_/solutions/kbase_insights/cues/suggested', () => {
			return {
			suggested_cues: [],
			refresh_date: new Date(),
			meta_information: {
				total_items: 0,
				training_status: 'success'
			}
			};
		});	

		this.server.db.suggestedCues.remove();
		this.server.db.assignedCues.remove();

		this.setProperties({
			learnMoreLink: 'https://support.freshservice.com/support/solutions/articles/50000003780-knowledge-insights-'
		});

		const successMsg = htmlSafe(this.intl.t('fs.knowledge_insights.not_enough_data_description', {
			learnMoreLink: this.learnMoreLink
		}));

		await render(hbs`<ModuleKnowledgeInsights/>`);

		assert.ok(KbaseInsights.emptyState.isVisible, 'Empty state is visible for success status');
		assert.ok(
			KbaseInsights.emptyState.message.text.includes(successMsg),
			'Correct message is shown for training_status: success and no cues'
		);
	});


});
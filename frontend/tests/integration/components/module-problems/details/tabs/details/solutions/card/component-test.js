import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, getContext } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { SOLUTIONS_CONFIG } from 'freshservice/constants/problems/common';
import { ARTICLE_IDS_BY_TYPE } from 'freshservice/constants/solutions/article';
import detailsPageObject from 'freshservice/tests/pages/components/module-problems/details/tabs/details';

module('Integration | Component | module-problems/details/tabs/details/solutions/card', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	this.renderComponent = async (solutionType = ARTICLE_IDS_BY_TYPE.PERMANENT) => {
		const context = getContext();
		const resp = await context.model.fetchSolutions();

		context.store.pushPayload({
			'problem': { 
				'id': context.model.id, 'articles': resp.articles
			}
		});

		context.solution = context.model.articles.find(article => article.articleType === solutionType);
		context.config = SOLUTIONS_CONFIG.find(config => config.articleTypeId === solutionType);
		
		await render(hbs `
			<ModuleProblems::Details::Tabs::Details::Solutions::Card
				@solution                = {{this.solution}}
				@model                   = {{this.model}}
				@config                  = {{this.config}}
				@unlinkSolution          = {{this.linkOrUnlinkSolution}}
				@editSolution            = {{this.editSolution}}
				@permissions             = {{this.permissions}}
				@solutionLabel           = {{this.config.labelKey}}
			/>
		`)
	}

	hooks.beforeEach(async function() {
		const enabledFeatures = {
			temp_features: []
		};

		stubCurrentAccount(enabledFeatures);

		this.store = this.owner.lookup('service:store');
		const createdProblem = this.server.create('problem');
		this.model = await this.store.findRecord('problem', createdProblem.id, {include: 'requester'});
		this.editSolution = () => {};

		this.permissions = {
			canEdit: true,
			solutions: {
				edit: true
			}
		}
	});

	test('should render all info for linked solution', async function(assert) {
		await this.renderComponent(ARTICLE_IDS_BY_TYPE.WORKAROUND);

		assert.ok(detailsPageObject.linkedSolutionCardExists, 'Solution card rendered');

		assert.equal(detailsPageObject.solutionTypeText, this.intl.t(this.config.labelKey), 'Solution type text rendered');
		assert.equal(detailsPageObject.solutionActionsBtnCount, 2, 'Solution action buttons are visible');

		assert.equal(detailsPageObject.solutionTitleText, this.solution.title, 'Title text is rendered');
		
		assert.equal(detailsPageObject.solutionDescText, this.solution.description, 'Description text is rendered');

		assert.equal(detailsPageObject.solutionAttachmentsCount, this.solution.attachments.length, 'Attachments available are shown');
	});

	test('should not render delete attachment when user does not have edit solution privilege', async function(assert) {
		this.permissions.solutions.edit = false;
		await this.renderComponent(ARTICLE_IDS_BY_TYPE.WORKAROUND);

		assert.notOk(detailsPageObject.solutionAttachmentDeleteExists, 'Attachment delete is not shown when user doesnt have edit solution privilege');
	})
});

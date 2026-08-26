import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Integration | Component | module-problems/details/tabs/details', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	this.renderComponent = async () => {
		await render(hbs `
		<ModuleProblems::Details::Tabs::Details
			@parentModel = {{this.model}}
			@permissions = {{this.permissions}}
			@options = {{this.options}}
		/>
		`)
		await settled();
	};

	hooks.beforeEach(async function() {
		const enabledFeatures = {
			temp_features: []
		};
		stubCurrentAccount(enabledFeatures);

		this.store = this.owner.lookup('service:store');

		let createdProblem = this.server.create('problem');
		this.model = await this.store.findRecord('problem', createdProblem.id, { include: 'requester' });
		this.permissions = {
			canEdit: true,
			solutions: {
				edit: true
			}
		}
	});

	hooks.afterEach(async function() {
		this.store.unloadAll('problem');
		this.owner.destroy('service:store');
	});

	test('Should render problem details tab component', async function(assert) {
		await this.renderComponent();

		assert.dom('.problem-details-description-wrapper').exists(null, 'Should have description section');
		assert.dom('.problem-planning').exists(null, 'Should have analysis section');
	});

	test('Should show loading spinner when fetching analysis fields is in progress', async function(assert) {
		this.options = {
			isAnalysisSectionLoading: true
		}

		await this.renderComponent();

		assert.dom('.is-loading-spinner').exists({ count: 1 }, 'Should show shimmer when fetching of planning fields is in progress');

		this.set('options.isAnalysisSectionLoading', false);

		assert.dom('.is-loading-spinner').doesNotExist('Should not shimmer once planning fields are fetched');
	});
});

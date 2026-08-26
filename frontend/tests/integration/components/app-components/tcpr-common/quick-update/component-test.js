import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, find } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';
import { MODULE_PLANNING_FIELDS } from 'freshservice/constants/common/planning-fields';

import QuickActions from 'freshservice/tests/pages/components/module-problems/details/quick-actions';

module('Integration | Component | app-components/tcpr-common/quick-update', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		const enabledFeatures = {
			temp_features: []
		};
		stubCurrentAccount(enabledFeatures);

		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('problems');

		this.isPlanningFieldsLoading = false;
		this.isSolutionLoading = false;
		this.module = MODULE_CONFIG.module;
		this.fields = MODULE_PLANNING_FIELDS[this.module];

		let createdModel = this.server.create(this.module);
		this.model = await this.store.findRecord(this.module, createdModel.id, { include: 'requester' });
		
		this.switchTab = () => {};
		this.quickActions = QuickActions.quickActions;
	});

	let renderUpdateActionComponent = async () => {
		await render(hbs `
		<AppComponents::TcprCommon::QuickUpdate
			@isPlanningFieldsLoading    = {{this.isPlanningFieldsLoading}}
			@isSolutionLoading			= {{this.isSolutionLoading}}
			@module						= {{this.module}}
			@model                      = {{this.model}}
			@switchTab                  = {{this.switchTab}}
		/>
		`)
	}

	let renderProblemUpdateActionComponent = async () => {
		await render(hbs `
		<AppComponents::TcprCommon::QuickUpdate
			@isPlanningFieldsLoading    = {{this.isPlanningFieldsLoading}}
			@isSolutionLoading			= {{this.isSolutionLoading}}
			@module						= {{this.module}}
			@model                      = {{this.model}}
			@switchTab                  = {{this.switchTab}}
		>
			<button type="button" class="btn-list-item problem-solution" role="menuitem" data-test-id="quick-update-problem-solution">
				{{t "fs.problems.new_problem_solution"}}
			</button>
			<button type="button" class="btn-list-item problem-workaround" role="menuitem" data-test-id="quick-update-problem-workaround">
				{{t "fs.problems.new_problem_workaround"}}
			</button>
		</AppComponents::TcprCommon::QuickUpdate>
		`)
	}

	test('it should be disabled if planning fields is loading', async function(assert) {
		this.isPlanningFieldsLoading = true;
		await renderUpdateActionComponent();
		const quickUpdateBtn = await find(this.quickActions.SELECTORS.QUICK_UPDATE_BTN);
		assert.dom(quickUpdateBtn).hasClass('disabled', 'Quick update btn is disabled when planning fields are loading');
	});

	test('it should be disabled if solution fields is loading', async function(assert) {
		this.isSolutionLoading = true;
		await renderUpdateActionComponent();
		const quickUpdateBtn = await find(this.quickActions.SELECTORS.QUICK_UPDATE_BTN);
		assert.dom(quickUpdateBtn).hasClass('disabled', 'Quick update btn is disabled when planning fields are loading');
	});

	test('it renders its options with respective content', async function(assert) {
		await renderProblemUpdateActionComponent();
		await this.quickActions.clickUpdateBtn();

		assert.equal(this.quickActions.updateDropdownItemsCount, 5, 'quick update dropdown items are rendered');
		let planningFields = this.store.peekAll('problem-planning-field');
		this.fields.forEach(async ({ fieldName, addText, editText }) => {
			const hasValue = planningFields.find(x => x.name === fieldName);
			const dropdownElem = await find(`[data-test-id='quick-update-${fieldName}']`);
			let expectedText = hasValue ? this.intl.t(editText) : this.intl.t(addText);
			assert.equal(dropdownElem.innerText, expectedText, `${fieldName} shows proper text`);
		});
	});
});

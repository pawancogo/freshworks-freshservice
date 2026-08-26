import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, getContext, settled } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import QuickActions from 'freshservice/tests/pages/components/module-problems/details/quick-actions';

import { MODULE_CONFIG } from 'freshservice/constants/problems/module-config';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | module-problems/details/quick-actions', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		stubCurrentAccount({ temp_features: [] });
		stubCurrentUser({ 
			privileges: ['edit_problems'],
			scoped_privileges: { 0: ['edit_problems'], 1: [], 2: [], 3: [] } 
		});

		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('problems');
		this.model = await this.store.findRecord('problem', 1, { include: 'requester' });
		this.canEdit = true;
		this.canDelete = true;
		this.canEditSolution = true;
		this.canShowSolution = true;
		this.hasTimeEntry = true;
		this.isDeleted = false;
		this.isClosed = false;
		this.module = MODULE_CONFIG.module;
		this.modulePlural = MODULE_CONFIG.modulePlural;
		this.associationsConfig = {
			showDropdown: true
		}
		this.quickActions = QuickActions.quickActions;
	});

	let generatePermissionsHash = () => {
		let context = getContext();
		context.permissions = {
			canEdit: context.canEdit,
			canDelete: context.canDelete,
			scopedEdit: context.scopedEdit,
			solutions: {
				show: context.canShowSolution,
				edit: context.canEditSolution
			}
		}
	}

	let renderActionsComponent = async () => {
		generatePermissionsHash();
		await render(hbs `
		<ModuleProblems::Details::QuickActions 
			@model 						= {{this.model}}
			@module						= {{this.module}}
			@modulePlural				= {{this.modulePlural}}
			@permissions 				= {{this.permissions}}
			@isClosedProblem 			= {{this.isClosed}}
			@isDeletedProblem 			= {{this.isDeleted}}
			@canViewTimeEntries 		= {{this.hasTimeEntry}}
			@associationsConfig = {{this.associationsConfig}}
		/>
		`)
	}

	test('Should render the component', async function(assert) {
		await renderActionsComponent()
		
		assert.ok(this.quickActions.exists, 'Quick actions bar is rendered');
	});

	test('Should render action buttons based on checks - only edit permission', async function(assert) {
		this.canDelete = false;
		this.hasTimeEntry = false;
		this.scopedEdit = true;

		await renderActionsComponent();

		assert.ok(this.quickActions.watcherActionExist, 'watcher button rendered');
		assert.ok(this.quickActions.editActionExist, 'edit button rendered');
		assert.ok(this.quickActions.updateActionExist, 'update button rendered');
		assert.ok(this.quickActions.associateActionExist, 'associate button rendered');
	})

	test('Should render action buttons based on checks - only delete permission', async function(assert) {
		this.canEdit = false;
		this.hasTimeEntry = false;
		await renderActionsComponent();

		assert.notOk(this.quickActions.editActionExist, 'edit button not rendered');
		assert.notOk(this.quickActions.updateActionExist, 'update button not rendered');
		assert.notOk(this.quickActions.associateActionExist, 'associate button not rendered');
	})

	test('should render solution quick update buttons in disabled state when user does not have edit solution privilege', async function(assert) {
		this.canEditSolution = false;
		this.canShowSolution = false;
		const resp = await this.model.fetchSolutions();
		resp.articles.shift();
		const expectedToasterMsg = this.intl.t('fs.errors.invalid_privilege');

		this.store.pushPayload({
			'problem': { 
				'id': this.model.id, 'articles': resp.articles
			}
		});

		await renderActionsComponent();

		await this.quickActions.clickUpdateBtn();

		assert.dom(this.quickActions.SELECTORS.PERMANENT_SOLUTION_BTN).isDisabled('Workaround quick update is disabled, as there is no privilege');
		assert.dom(this.quickActions.SELECTORS.WORKAROUND_BTN).isDisabled('Workaround quick update is disabled, as there is no privilege');

		await this.quickActions.hoverStartPermanentBtn();
		await settled();

		const tooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
		assert.ok(
			tooltipElement,
			'Tooltip should be visible'
		);
		assert.equal(
			tooltipElement.textContent.trim(),
			expectedToasterMsg,
			'Expected toaster message is shown when disabled without privilege'
		);

		await this.quickActions.hoverStartWorkaroundBtn();
		await settled();

		const workaroundTooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
		assert.ok(
			workaroundTooltipElement,
			'Workaround tooltip should be visible'
		);
		assert.equal(
			workaroundTooltipElement.textContent.trim(),
			expectedToasterMsg,
			'Expected toaster message is shown when disabled without privilege'
		);
	});

	test('should render solution quick update buttons in disabled state when solution is external solution', async function(assert) {
		const resp = await this.model.fetchSolutions();
		const expectedToasterMsg = this.intl.t('fs.problems.details.solution.cannot_edit_external');

		this.store.pushPayload({
			'problem': { 
				'id': this.model.id, 'articles': resp.articles
			}
		});

		await renderActionsComponent();

		await this.quickActions.clickUpdateBtn();

		assert.dom(this.quickActions.SELECTORS.PERMANENT_SOLUTION_BTN).isDisabled('Permanent solution quick update is disabled, as there is no privilege');
		
		await this.quickActions.hoverStartPermanentBtn();
		await settled();

		const tooltipElement = document.querySelector('[data-tippy-root] .tippy-content');
		assert.ok(
			tooltipElement,
			'Tooltip should be visible'
		);
		assert.equal(
			tooltipElement.textContent.trim(),
			expectedToasterMsg,
			'Expected toaster message is shown when disabled for external solution'
		);
	});
});

import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import sinon from 'sinon';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import detailsPageObject from 'freshservice/tests/pages/components/module-problems/details/tabs/details';

module('Integration | Component | module-problems/details/tabs/details/solutions', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	this.renderComponent = async () => {
		await render(hbs `
		<ModuleProblems::Details::Tabs::Details::Solutions
			@model 				= {{this.model}}
			@permissions 	= {{this.permissions}}
		/>
		`)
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
			solutions: {
				show: true
			}
		};
	});

	hooks.afterEach(async function() {
		this.store.unloadAll('problem');
		this.owner.destroy('service:store');
	});

	test('Should show add Permanent/Workaround solutions links when Agent has edit problem permissions', async function(assert) {
		await this.renderComponent();

		assert.dom('[data-test-id="solution-add-wrapper"] .btn-link:not([disabled])').exists({ count: 2 },'Both Permanent and Workaround links are present');
	});

	test('Should show add Permanent/Workaround solutions links in disabled state when Agent has no edit problem permissions', async function(assert) {
		this.permissions.solutions.show = false;
		await this.renderComponent();

		assert.dom('[data-test-id="solution-add-wrapper"] .btn-link[disabled]').exists({count: 2}, 'Both Permanent and Workaround links are disabled');
	});

	test('Should be able to link permanent solution', async function(assert) {
		const successMsg = spyFlashMessage('success');
		const expectedSuccessMsg = this.intl.t('fs.problems.details.solution.add_success_msg');
		await this.renderComponent();

		await detailsPageObject.openPermanentSolutionModal();

		assert.dom('.ember-modal-dialog.insert-solution-modal').exists('Side Modal for inserting Permanent solution is open');
		assert.dom('.solution-card-wrapper').exists({ count: 41 },'41 Permanent solution are present in DB');

		await detailsPageObject.insertSolutionContent();
		successMsg.calledOnceWithExactly(expectedSuccessMsg, "Link success toaster message is shown");
		assert.dom('.ember-modal-dialog.insert-solution-modal').doesNotExist('Side Modal is closed on successful insertion');

		assert.dom('[data-test-id="solution-list-wrapper"] [data-test-id="linked-solution-card"]').exists({count: 1}, 'Solution linked successfully');
		assert.dom('[data-test-id="linked-solution-card"] [data-test-id="linked-solution-type"]').containsText(this.intl.t('fs.problems.details.solution.permanent'), 'Permanent solution content added');
	});

	test('Should be able to link workaround solution', async function(assert) {
		const successMsg = spyFlashMessage('success');
		const expectedSuccessMsg = this.intl.t('fs.problems.details.solution.add_success_msg');
		await this.renderComponent();

		await detailsPageObject.openWorkaroundSolutionModal();

		assert.dom('.ember-modal-dialog.insert-solution-modal').exists('Side Modal for inserting Workaround solution is open');
		assert.dom('.solution-card-wrapper').exists({ count: 1 },'1 Workaround solution is present in DB');

		await detailsPageObject.insertSolutionContent();
		successMsg.calledOnceWithExactly(expectedSuccessMsg, "Link success toaster message is shown");
		assert.dom('.ember-modal-dialog.insert-solution-modal').doesNotExist('Side Modal is closed on successful insertion');

		assert.dom('[data-test-id="solution-list-wrapper"] [data-test-id="linked-solution-card"]').exists({count: 1}, 'Solution linked successfully');
		assert.dom('[data-test-id="linked-solution-card"] [data-test-id="linked-solution-type"]').containsText(this.intl.t('fs.common.workaround'), 'Workaround content added');
	});

	test('Should show error flash message if linking solution is failed', async function(assert) {
		this.server.put('/api/_/problems/:id/solutions/:id', { errors: [] }, 400);

		const dangerFlashSpy = spyFlashMessage('danger');

		await this.renderComponent();

		await detailsPageObject.openWorkaroundSolutionModal();

		assert.dom('.solution-card-wrapper').exists({ count: 1 },'1 Workaround solution is present in DB');

		await detailsPageObject.insertSolutionContent();
		assert.ok(dangerFlashSpy.calledOnce, 'Linking Solution is failed with 500 error');
	});

	test('should be able to perform all actions on the solutions linked', async function(assert) {
		const successToaster = spyFlashMessage('success');

		const windowOpenStub = sinon.stub(window, 'open');
		this.permissions = {
			canEdit: true,
			solutions: {
				show: true,
				edit: true
			}
		}
		const resp = await this.model.fetchSolutions();

		this.store.pushPayload({
			'problem': { 
				'id': this.model.id, 'articles': resp.articles
			}
		});

		await this.renderComponent();

		assert.notOk(detailsPageObject.permSolutionActionEditBtnExists, 'External Solution can not be edited');

		await detailsPageObject.clickPermSolutionActionDetachBtn();

		await click('[data-test-id="modal-submit"]');

		assert.ok(successToaster.calledOnce, 'Detached permanent solution successfully');

		await settled();
		windowOpenStub.resetHistory();

		await click('[data-test-id="edit-workaround-btn"]');

		assert.ok(windowOpenStub.calledOnce, 'Open in new tab is triggered when clicked on edit workaround');
		assert.ok(
			String(windowOpenStub.firstCall.args[0]).includes('/a/solutions/articles/55/edit'),
			'window.open targets the workaround article edit URL'
		);
		windowOpenStub.restore();
	});
});

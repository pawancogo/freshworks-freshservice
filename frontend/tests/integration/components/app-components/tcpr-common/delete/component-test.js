import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { pluralize } from 'ember-inflector';
import sinon from 'sinon';

import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import QuickActions from 'freshservice/tests/pages/components/module-problems/details/quick-actions';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

const MODULES = {
	problem: 'problem',
	change: 'change'
};

module('Integration | Component | app-components/tcpr-common/delete', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	const CURRENT_USER = {
		privileges: ['delete_problems', 'delete_changes'],
		language: 'en'
	}

	hooks.beforeEach(async function() {
		const enabledFeatures = {
			temp_features: []
		};
		stubCurrentAccount(enabledFeatures);
		stubCurrentUser(CURRENT_USER);

		this.store = this.owner.lookup('service:store');
		this.flashMessages = this.owner.lookup('service:flashMessages');
		this.router = this.owner.lookup('service:router');

		this.server.loadFixtures('problems');
		const problems = await this.store.findAll('problem');
		this.set('problems', [...problems.toArray()]);

		this.server.loadFixtures('changes');
		const changes = await this.store.findAll('change');
		this.set('changes', [...changes.toArray()]);

		this.showConfirmation = null;
		this.setChildReference = () => {};
		this.onActionSuccessCallback = () => {};
		this.cancelCb = () => {};

		this.quickActions = QuickActions.quickActions;
		this.actionType = null;
	});

	let renderDeleteComponent = async (module) => {
		this.module = module;
		this.modulePlural = pluralize(module);

		await render(hbs `
			<AppComponents::TcprCommon::Delete
				@actionType					= {{this.actionType}}
				@selectedItems				= {{this.model}}
				@showConfirmation			= {{this.showConfirmation}}
				@isShowPage					= {{true}}
				@module						= {{this.module}}
				@modulePlural				= {{this.modulePlural}}
				@successCallback			= {{this.onActionSuccessCallback}}
				@cancelCallback				= {{this.cancelCb}}
			/>
		`)
	}

	let renderDeleteComponentForBulkAction = async () => {
		await render(hbs `
			<AppComponents::TcprCommon::Delete
				@actionType					= {{this.actionType}}
				@selectedItems				= {{this.selectedItems}}
				@showConfirmation			= {{this.showConfirmation}}
				@isShowPage					= {{false}}
				@module						= {{this.module}}
				@modulePlural				= {{this.modulePlural}}
				@successCallback			= {{this.onBulkActionSuccessCallback}}
				@updateModal				= {{this.updateModal}}
				@resetSelectionCallback		= {{this.resetSelectionCallback}}
				@cancelCallback				= {{this.cancelCb}}
				@deleteForeverToasterKey	= {{this.deleteForeverToasterKey}}
			/>
		`)
	}

	async function getComponentPropsForBulkAction(store, module = 'problem', config = {}) {
		const entities = await store.findAll(module);
		return {
			module,
			modulePlural: `${module}s`,
			selectedItems: [...entities.toArray()],
			deleteForeverToasterKey: `fs.${module}s.errors.delete_forever_success`,
			...config
		}
	}

	test('it awaits confirmation for deletion', async function(assert) {
		this.actionType = 'delete';
		this.showConfirmation = true;

		let createdProblem = this.server.create('problem');
		this.model = await this.store.findRecord('problem', createdProblem.id, { include: 'requester' });

		await renderDeleteComponent(MODULES.problem);

		assert.ok(this.quickActions.deleteConfirmModalExist, 'confirmation popup shows up');
	});

	test('it trigger deletion', async function(assert) {
		const successFlash = spyFlashMessage('success');

		this.actionType = 'delete';

		let createdProblem = this.server.create('problem');
		this.model = await this.store.findRecord('problem', createdProblem.id, { include: 'requester' });

		await renderDeleteComponent(MODULES.problem);

		assert.ok(successFlash.calledOnce);
	});

	test('it handles delete failure 5XX error handling cases', async function(assert) {
		this.server.delete('/api/_/problems/:id', {}, 500);

		this.actionType = 'delete';

		const failureFlash = spyFlashMessage('danger');

		let deleteProblem = this.server.create('problem', 'asDeleted');
		this.model = await this.store.findRecord('problem', deleteProblem.id, { include: 'requester' });

		await renderDeleteComponent(MODULES.problem);

		assert.ok(failureFlash.calledOnce);
	})

	test('it handles delete failure 4XX error handling cases', async function(assert) {
		this.server.delete('/api/_/problems/:id', {}, 403);

		this.actionType = 'delete';

		const failureFlash = spyFlashMessage('danger');

		let createdProblem = this.server.create('problem');
		this.model = await this.store.findRecord('problem', createdProblem.id, { include: 'requester' });

		await renderDeleteComponent(MODULES.problem);

		assert.ok(failureFlash.calledOnce);
	})

	test('it renders restore button, and triggers restore', async function(assert) {
		this.actionType = 'restore';
		const successFlash = spyFlashMessage('success');

		let deleteProblem = this.server.create('problem', 'asDeleted');
		this.model = await this.store.findRecord('problem', deleteProblem.id, { include: 'requester' });

		await renderDeleteComponent(MODULES.problem);

		assert.ok(successFlash.calledOnce);
	});

	test('it handles restore failure error handling cases', async function(assert) {
		this.server.put('/api/_/problems/:id/restore', {}, 403);

		this.actionType = 'restore';
		const failureFlash = spyFlashMessage('danger');

		let deleteProblem = this.server.create('problem', 'asDeleted');
		this.model = await this.store.findRecord('problem', deleteProblem.id, { include: 'requester' });

		await renderDeleteComponent(MODULES.problem);

		assert.ok(failureFlash.calledOnce);
	})

	test('it renders delete forever button, and triggers it', async function(assert) {
		this.actionType = 'deleteForever';
		const successFlash = spyFlashMessage('success');

		let deleteProblem = this.server.create('problem', 'asDeleted');
		this.model = await this.store.findRecord('problem', deleteProblem.id, { include: 'requester' });

		await renderDeleteComponent(MODULES.problem);

		assert.ok(successFlash.calledOnce);
	});

	test('it handles restore failure error handling cases', async function(assert) {
		this.server.delete('/api/_/problems/delete-forever', {}, 403);

		this.actionType = 'deleteForever';
		const failureFlash = spyFlashMessage('danger');

		let deleteProblem = this.server.create('problem', 'asDeleted');
		this.model = await this.store.findRecord('problem', deleteProblem.id, { include: 'requester' });

		await renderDeleteComponent(MODULES.problem);

		assert.ok(failureFlash.calledOnce);
	});

	test('it renders a restore success message on successful bulk restore of entities', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy(() => {});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.problems.errors.restore_success_message_plural', {
				count: this.problems.length
			}));
		});
		this.flashMessages.success = successSpy;

		this.actionType = 'restore';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.problem));
		await renderDeleteComponentForBulkAction();

		assert.true(successSpy.calledOnce);
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('it renders a danger flash message when then entities are partially restored', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy(() => {});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const updateModalSpy = sinon.spy();
		this.set('updateModal', updateModalSpy);

		const dangerSpy = sinon.spy((message, config) => {
			assert.equal(message, null);
			assert.true(config.sticky);
			assert.equal(config.messages.length, 3);
			assert.equal(config.messages[1].text, this.intl.t('fs.tcpr_common.bulk_actions.restore_failure_message'));
			assert.equal(config.messages[2].text, this.intl.t('fs.problems.errors.restore_success_message_plural', {
				count: 3
			}));
		});
		this.flashMessages.danger = dangerSpy;

		this.server.put('/api/_/problems/restore-multiple', () => ({
			success: 'partial',
			errors: [{
				ids: [...this.problems.map((problem) => problem.id).slice(0, 2)]
			}],
		}), 200);

		this.actionType = 'restore';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.problem));
		await renderDeleteComponentForBulkAction();

		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
		assert.true(updateModalSpy.calledTwice);
		assert.ok(updateModalSpy.withArgs('bulkFailedItemsInfo').calledOnce);
		assert.ok(updateModalSpy.withArgs('bulkSelectedItems').calledOnce);
		assert.true(dangerSpy.calledOnce);
	});

	test('it renders a something went wrong flash message when bulk restore fails due to server issue', async function (assert) {
		const resetSelectionCallbackSpy = sinon.spy(() => {});
		this.set('resetSelectionCallback', resetSelectionCallbackSpy);

		const onBulkActionSuccessCallbackSpy = sinon.spy(() => {});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const dangerSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.errors.something_went_wrong'));
		});
		this.flashMessages.danger = dangerSpy;

		this.server.put('/api/_/problems/restore-multiple', () => null, 500);

		this.actionType = 'restore';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.problem));
		await renderDeleteComponentForBulkAction();

		assert.true(onBulkActionSuccessCallbackSpy.notCalled);
		assert.true(resetSelectionCallbackSpy.calledOnce);
		assert.true(dangerSpy.calledOnce);
	});

	test('it renders a custom message when on delete forever success when deleteForeverToasterKey is passed', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.problems.errors.delete_forever_success'));
		});
		this.flashMessages.success = successSpy;

		this.actionType = 'deleteForever';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.problem));
		await renderDeleteComponentForBulkAction();

		assert.true(successSpy.calledOnce);
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('it renders a delete success message on successful bulk delete of entities', async function(assert) {
		const successSpy = sinon.spy((message, config) => {
			assert.equal(config.messages.length, 2);
			assert.equal(config.messages[0].text, this.intl.t('fs.problems.errors.delete_success_message_plural', {
				count: this.problems.length,
			}));
			assert.equal(config.messages[1].link.text, this.intl.t('fs.common.undo'));
			assert.true(config.sticky);
		});
		this.flashMessages.success = successSpy;

		const onBulkActionSuccessCallbackSpy = sinon.spy((cbObj) => {
			assert.true(typeof cbObj.restoreAction === 'function');
		});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		this.actionType = 'delete';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.problem));
		await renderDeleteComponentForBulkAction();

		assert.true(successSpy.calledOnce);
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('it calls the passed callback on partial success of delete with one entity failed', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy((cbObj) => {
			assert.true(typeof cbObj.restoreAction === 'function');
		});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		this.server.delete('/api/_/problems/delete-multiple', async () => {
			return {
				success: 'partial',
				errors: [
					{
						'ids': [...this.problems.slice(0, 1).map((problem) => problem.displayId)]
					}
				]
			}
		}, 200);
		this.actionType = 'delete';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.problem));
		await renderDeleteComponentForBulkAction();

		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('it calls the passed callback (updateModal) on partial success of delete', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy((cbObj) => {
			assert.true(typeof cbObj.restoreAction === 'function');
		});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		this.server.delete('/api/_/problems/delete-multiple', async () => {
			return {
				success: 'partial',
				errors: [
					{
						'ids': [...this.problems.slice(0, 2).map((problem) => problem.displayId)]
					}
				]
			}
		}, 200);

		const updateModalSpy = sinon.spy();
		this.set('updateModal', updateModalSpy);

		this.actionType = 'delete';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.problem));
		await renderDeleteComponentForBulkAction();

		assert.true(updateModalSpy.calledTwice);
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
	});

	test('it renders a something went wrong flash message when bulk delete fails due to server issue', async function (assert) {
		const resetSelectionCallbackSpy = sinon.spy(() => {});
		this.set('resetSelectionCallback', resetSelectionCallbackSpy);

		const onBulkActionSuccessCallbackSpy = sinon.spy(() => {});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const dangerSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.errors.something_went_wrong'));
		});
		this.flashMessages.danger = dangerSpy;

		this.server.delete('/api/_/problems/delete-multiple', () => null, 500);

		this.actionType = 'delete';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.problem));
		await renderDeleteComponentForBulkAction();

		assert.true(onBulkActionSuccessCallbackSpy.notCalled);
		assert.true(resetSelectionCallbackSpy.calledOnce);
		assert.true(dangerSpy.calledOnce);
	});

	test('it renders a delete forever success message on clicking empty trash', async function (assert) {
		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.problems.errors.delete_forever_success'));
		});
		this.flashMessages.success = successSpy;

		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		this.actionType = 'emptyTrash';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.problem));
		await renderDeleteComponentForBulkAction();

		assert.true(onBulkActionSuccessCallbackSpy.calledOnce);
		assert.true(successSpy.calledOnce);
	});

	test('it renders a something went wrong message when empty trash is clicked and there is an API failure', async function (assert) {
		const dangerSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.errors.something_went_wrong'));
		});
		this.flashMessages.danger = dangerSpy;

		const onBulkActionSuccessCallbackSpy = sinon.spy();
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		this.server.delete('/api/_/problems/empty-trash', () => {}, 403);

		this.actionType = 'emptyTrash';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.problem));
		await renderDeleteComponentForBulkAction();

		assert.true(onBulkActionSuccessCallbackSpy.notCalled);
		assert.true(dangerSpy.calledOnce);
	});


	/*
		Change module related test cases
	*/
	test('Change module - it renders a delete success message on successful bulk delete of entities', async function(assert) {
		const successSpy = sinon.spy((message, config) => {
			assert.equal(config.messages.length, 2);
			assert.equal(config.messages[0].text, this.intl.t('fs.changes.errors.delete_success_message_plural', {
				count: this.changes.length,
			}));
			assert.equal(config.messages[1].link.text, this.intl.t('fs.common.undo'));
			assert.true(config.sticky);
		});
		this.flashMessages.success = successSpy;

		const onBulkActionSuccessCallbackSpy = sinon.spy((cbObj) => {
			assert.true(typeof cbObj.restoreAction === 'function');
		});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		this.actionType = 'delete';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.change));
		await renderDeleteComponentForBulkAction();

		assert.true(successSpy.calledOnce, 'Changed has been deleted successfully');
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce, 'Succuss callback called as expected');
	});

	test('Change module - it renders a restore success message on successful bulk restore of entities', async function(assert) {
		const onBulkActionSuccessCallbackSpy = sinon.spy(() => {});
		this.set('onBulkActionSuccessCallback', onBulkActionSuccessCallbackSpy);

		const successSpy = sinon.spy((message) => {
			assert.equal(message, this.intl.t('fs.changes.errors.restore_success_message_plural', {
				count: this.changes.length
			}));
		});
		this.flashMessages.success = successSpy;

		this.actionType = 'restore';

		setProperties(this, await getComponentPropsForBulkAction(this.store, MODULES.change));
		await renderDeleteComponentForBulkAction();

		assert.true(successSpy.calledOnce, 'Changed has been restored successfully');
		assert.true(onBulkActionSuccessCallbackSpy.calledOnce, 'Succuss callback called as expected');
	});
});

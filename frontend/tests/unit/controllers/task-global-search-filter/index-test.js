import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Unit | Controller | task-global-search-filter', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	let controller, sinon;

	hooks.beforeEach(function () {
		sinon = getSinonContext();
		controller = this.owner.lookup('controller:task-global-search-filter/index');
		stubCurrentAccount();
	});

	test('Should show the component when setShowComponent is invoked', function (assert) {
			controller.setShowComponent();
			assert.true(controller.showComponent, "Task global search filter component is visible");
	});

	test('Show hide the component and trigger the iframe event when closeModal is invoked', function(assert) {
			const postMessageEvent = sinon.spy(window.parent, 'postMessage');
			controller.setShowComponent();
			controller.closeModal();
			assert.false(controller.showComponent, "Task global search filter component is hidden");
			assert.ok(postMessageEvent.calledOnce, "Iframe event is triggered");
	})

	test('Should set the applied query hash when setAppliedQueryHash is invoked', function(assert) {
		const appliedQueryHash = [{ condition: 'taskable_type', value: ['1'], operator: 'is_in', type: 'default', ff_name: 'default' }];
		controller.setAppliedQueryHash({
			queryHash: appliedQueryHash,
			filteredFields: []
		});
		assert.equal(controller.appliedQueryHash, appliedQueryHash, "Applied query hash is set");
	});

	test('Should clear the applied query hash and unload view from store when setAppliedQueryHash is invoked with queryHash null', function(assert) {
		const store = controller.store;
		const unloadRecordSpy = sinon.spy(store, 'unloadRecord');
		
		// Create a mock view record in the store
		const view = store.createRecord('task-filter', {
			id: 'my_tasks'
		});
		
		// Verify view exists in store
		const peekedView = store.peekRecord('task-filter', 'my_tasks');
		assert.ok(peekedView, "View exists in store before unload");
		
		controller.setAppliedQueryHash({
			queryHash: null,
			filteredFields: []
		});
		
		assert.equal(controller.appliedQueryHash, null, "Applied query hash is cleared");
		assert.ok(unloadRecordSpy.calledWith(view), "unloadRecord is called with the view");
	});

	test('Should handle parent update, clear applied query hash and unload view from store when handleParentUpdate is invoked with reset-filters', function(assert) {
		const store = controller.store;
		const unloadRecordSpy = sinon.spy(store, 'unloadRecord');
		
		// Create a mock view record in the store
		const view = store.createRecord('task-filter', {
			id: 'my_tasks'
		});
		
		// Verify view exists in store
		const peekedView = store.peekRecord('task-filter', 'my_tasks');
		assert.ok(peekedView, "View exists in store before unload");
		
		const payload = { action: 'reset-filters' };
		controller.handleParentUpdate(payload);
		
		assert.equal(controller.appliedQueryHash, null, "Applied query hash is cleared");
		assert.ok(unloadRecordSpy.calledWith(view), "unloadRecord is called with the view");
	});

	test('Should load filters from URL query parameter when filter_options is present and valid', function(assert) {
		const validQueryHash = [
			{ condition: 'taskable_type', operator: 'is_in', value: ['0'], ff_name: 'default', type: 'default' },
			{ condition: 'workspace_id', operator: 'is', value: ['2'], type: 'default' }
		];
		const encodedFilterOptions = encodeURIComponent(JSON.stringify(validQueryHash));
		
		// Mock URLSearchParams to return our filter options
		const urlParamsStub = sinon.stub(window, 'URLSearchParams').callsFake(() => {
			return { get: () => encodedFilterOptions };
		});
		
		controller.loadFiltersFromUrl();
		assert.deepEqual(controller.appliedQueryHash, validQueryHash, "Applied query hash is loaded from URL");
		
		// Restore
		urlParamsStub.restore();
	});
});

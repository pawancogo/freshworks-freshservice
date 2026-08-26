import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { settled } from '@ember/test-helpers';
import { t } from 'ember-intl/test-support';
import sinon from 'sinon';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Unit | Route | journeys/activities/view/show', function (hooks) {
  setupTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  let route;
  let mockView;

  hooks.beforeEach(function () {
    this.sinon = getSinonContext();
    this.store = this.owner.lookup('service:store');
    this.flashMessages = this.owner.lookup('service:flashMessages');
    this.flashMessages.danger = this.sinon.spy();
    route = this.owner.lookup('route:journeys/activities/view/show');

    mockView = {
      id: 'test-view-activities',
      queryHash: [],
      advancedQueryHash: null,
      hasDirtyAttributes: false,
      rollbackAttributes: sinon.stub(),
    };

    sinon.stub(route, '_getView').resolves(mockView);
  });

  hooks.afterEach(function () {
    sinon.restore();
  });

  test('it exists', function (assert) {
    assert.ok(route);
  });

  test('_isNavigatedFromDashboard returns true when default_query is 1', function (assert) {
    assert.true(route._isNavigatedFromDashboard({ default_query: 1 }));
    assert.true(route._isNavigatedFromDashboard({ default_query: '1' }));
  });

  test('_isNavigatedFromDashboard returns false when default_query is not 1', function (assert) {
    assert.false(route._isNavigatedFromDashboard({ default_query: 0 }));
    assert.false(route._isNavigatedFromDashboard({ default_query: '0' }));
    assert.false(route._isNavigatedFromDashboard({}));
  });

  test('_loadView returns view when store.findRecord resolves', async function (assert) {
    const view = { id: 'v1' };
    sinon.stub(this.store, 'findRecord').resolves(view);
    const handleFailure = sinon.stub();

    const result = await route._loadView('v1', handleFailure);

    assert.strictEqual(result, view, 'returns resolved view');
    assert.ok(this.store.findRecord.calledOnceWith(route.moduleConfig.moduleViewModel, 'v1', { reload: true }));
    assert.ok(handleFailure.notCalled);
  });

  test('_loadView calls handleFailure when store.findRecord rejects', async function (assert) {
    const err = { errors: [{ status: '404' }] };
    sinon.stub(this.store, 'findRecord').rejects(err);
    const handleFailure = sinon.stub();

    await route._loadView('v1', handleFailure);

    assert.ok(handleFailure.calledOnce, 'handleFailure called once');
    assert.strictEqual(handleFailure.firstCall.args[0], err);
  });

  test('_getView returns view and sets moduleService.viewSelected when _loadView resolves', async function (assert) {
    sinon.restore();
    sinon.stub(route, '_loadView').resolves(mockView);

    const result = await route._getView('test-view-activities');

    assert.strictEqual(result, mockView);
    await settled();
    assert.deepEqual(route.moduleService.viewSelected, { view: mockView.id });
  });

  test('_getView handleFailure runs on _loadView reject: clears service, transitions to default view', async function (assert) {
    sinon.restore();
    const rejectErr = { errors: [{ status: String(HTTP_STATUS_CODES.NotFound) }] };
    sinon.stub(this.store, 'findRecord').rejects(rejectErr);
    route.transitionTo = sinon.stub();
    route.moduleService.clearViewQueryHash = sinon.stub();
    route.moduleService.clearPageParams = sinon.stub();

    const result = await route._getView('bad-id');

    assert.strictEqual(result, undefined);
    assert.ok(
      this.flashMessages.danger.calledOnceWith(t('fs.errors.generic_error')),
      'flashMessage.danger called with generic error'
    );
    assert.ok(route.moduleService.clearViewQueryHash.calledOnce);
    assert.ok(route.moduleService.clearPageParams.calledOnce);
    assert.deepEqual(route.moduleService.viewSelected, { view: route.moduleConfig.defaultView });
    assert.ok(route.transitionTo.calledOnceWith(route.moduleConfig.viewRoute, route.moduleConfig.defaultView));
  });

  test('_getView handleFailure unloads unknown record when error is 404/403 and peekRecord returns record', async function (assert) {
    sinon.restore();
    const peekRecord = { id: 'bad-id' };
    sinon.stub(this.store, 'findRecord').rejects({ errors: [{ status: String(HTTP_STATUS_CODES.NotFound) }] });
    sinon.stub(this.store, 'peekRecord').withArgs(route.moduleConfig.moduleViewModel, 'bad-id').returns(peekRecord);
    sinon.stub(this.store, 'unloadRecord');
    route.transitionTo = sinon.stub();
    route.moduleService.clearViewQueryHash = sinon.stub();
    route.moduleService.clearPageParams = sinon.stub();

    await route._getView('bad-id');

    assert.ok(
      this.flashMessages.danger.calledOnceWith(t('fs.errors.generic_error')),
      'flashMessage.danger called with generic error'
    );
    assert.ok(this.store.unloadRecord.calledOnceWith(peekRecord));
  });

  test('_getView handleFailure does not unload when peekRecord returns null', async function (assert) {
    sinon.restore();
    sinon.stub(this.store, 'findRecord').rejects({ errors: [{ status: String(HTTP_STATUS_CODES.Forbidden) }] });
    sinon.stub(this.store, 'peekRecord').returns(null);
    const unloadStub = sinon.stub(this.store, 'unloadRecord');
    route.transitionTo = sinon.stub();
    route.moduleService.clearViewQueryHash = sinon.stub();
    route.moduleService.clearPageParams = sinon.stub();

    await route._getView('bad-id');

    assert.ok(
      this.flashMessages.danger.calledOnceWith(t('fs.errors.generic_error')),
      'flashMessage.danger called with generic error'
    );
    assert.ok(unloadStub.notCalled);
  });

  test('model returns params and view when default_query is 1 (dashboard), with optional pagination', async function (assert) {
    const params = {
      view: 'test-view-activities',
      default_query: 1,
      page: 2,
      per_page: 50,
      order_by: 'created_at',
      order_type: 'desc',
    };

    const resultPromise = route.model(params);
    await settled();
    const result = await resultPromise;

    assert.ok(route._getView.calledOnce, '_getView called once');
    assert.strictEqual(route._getView.firstCall.args[0], 'test-view-activities', '_getView called with view id');
    assert.deepEqual(result.params, params, 'params returned correctly');
    assert.equal(result.view, mockView, 'view returned correctly');
  });

  test('model sets moduleService.viewSelected and returns params when default_query is not 1', async function (assert) {
    const params = {
      view: 'my-view',
      page: 1,
    };

    const resultPromise = route.model(params);
    await settled();
    const result = await resultPromise;

    assert.ok(route._getView.notCalled, '_getView not called');
    assert.deepEqual(route.moduleService.viewSelected, { view: 'my-view' }, 'viewSelected set from params.view');
    assert.deepEqual(result.params, params, 'params returned correctly');
    assert.strictEqual(result.view, undefined, 'view is undefined');
  });

  test('model returns params and view when _getView resolves null', async function (assert) {
    route._getView.resolves(null);

    const params = { view: 'non-existent', default_query: '1' };

    const resultPromise = route.model(params);
    await settled();
    const result = await resultPromise;

    assert.deepEqual(result.params, params, 'params returned when view is null');
    assert.strictEqual(result.view, null, 'null view returned correctly');
  });

  test('afterModel dashboard with view: updates view and params when not hasAdvancedFiltersFeature', async function (assert) {
    const params = { view: 'test-view-activities', default_query: 1 };
    route.moduleService.viewQueryHash = '[{"condition":"status","value":"open"}]';

    const resultPromise = route.model(params);
    await settled();
    const modelResult = await resultPromise;
    route.afterModel(modelResult);

    assert.deepEqual(modelResult.view.queryHash, route.moduleService.viewQueryHash, 'view.queryHash set from moduleService');
    assert.strictEqual(modelResult.params.query_hash, JSON.stringify(route.moduleService.viewQueryHash), 'params.query_hash persisted');
  });

  test('afterModel dashboard with view and hasAdvancedFiltersFeature: advanced filter view branch', function (assert) {
    route.hasAdvancedFiltersFeature = true;
    const view = {
      id: 'adv-view',
      queryHash: null,
      advancedQueryHash: { all: [] },
    };
    const params = { view: 'adv-view', default_query: 1 };
    route.moduleService.viewAdvancedQueryHash = { all: [{ condition: 'status', value: 'open' }] };

    route.afterModel({ params, view });

    assert.deepEqual(view.advancedQueryHash, route.moduleService.viewAdvancedQueryHash);
    assert.strictEqual(view.queryHash, null);
    assert.strictEqual(params.advanced_query_hash, JSON.stringify(route.moduleService.viewAdvancedQueryHash));
  });

  test('afterModel dashboard with view and hasAdvancedFiltersFeature: basic filter view branch', function (assert) {
    route.hasAdvancedFiltersFeature = true;
    const view = {
      id: 'basic-view',
      queryHash: [],
      advancedQueryHash: null,
    };
    const params = { view: 'basic-view', default_query: 1 };
    route.moduleService.viewQueryHash = '[{"condition":"status","value":"open"}]';

    route.afterModel({ params, view });

    assert.deepEqual(view.queryHash, route.moduleService.viewQueryHash);
    assert.strictEqual(view.advancedQueryHash, null);
    assert.strictEqual(params.query_hash, JSON.stringify(route.moduleService.viewQueryHash));
  });

  test('afterModel dashboard with view null: handleDepartmentSearch called, no view/params update', function (assert) {
    const params = { default_query: 1, advanced_query_hash: '{}' };
    const modelResult = { params, view: null };

    route.afterModel(modelResult);

    assert.strictEqual(modelResult.view, null);
    assert.notOk('query_hash' in modelResult.params);
  });

  test('afterModel non-dashboard with query_hash: syncs moduleService and view', function (assert) {
    const params = { view: 'my-view', query_hash: '[{"condition":"status","value":"open"}]' };
    const view = { id: 'my-view', queryHash: null, advancedQueryHash: null };

    route.afterModel({ params, view });

    assert.deepEqual(route.moduleService.viewQueryHash, JSON.parse(params.query_hash), 'moduleService.viewQueryHash set');
    assert.deepEqual(view.queryHash, JSON.parse(params.query_hash), 'view.queryHash set');
  });

  test('afterModel non-dashboard with advanced_query_hash: syncs moduleService and view', function (assert) {
    const params = { view: 'my-view', advanced_query_hash: '{"all":[{"condition":"status","value":"open"}]}' };
    const view = { id: 'my-view', queryHash: null, advancedQueryHash: null };

    route.afterModel({ params, view });

    assert.deepEqual(route.moduleService.viewAdvancedQueryHash, JSON.parse(params.advanced_query_hash), 'moduleService.viewAdvancedQueryHash set (getter returns parsed object)');
    assert.deepEqual(view.advancedQueryHash, JSON.parse(params.advanced_query_hash), 'view.advancedQueryHash set');
  });

  test('afterModel non-dashboard with query params but view undefined: does not set viewQueryHash on service', function (assert) {
    const params = { view: 'my-view', query_hash: '[{"condition":"workspace_id","value":[1]}]' };
    const previousQueryHash = route.moduleService.viewQueryHash;
    route.afterModel({ params, view: undefined });

    assert.deepEqual(route.moduleService.viewQueryHash, previousQueryHash, 'viewQueryHash unchanged when view undefined');
  });

  test('afterModel neither dashboard nor query params: no-op', function (assert) {
    const params = { view: 'my-view' };
    const view = { id: 'my-view' };

    route.afterModel({ params, view });

    assert.deepEqual(params, { view: 'my-view' });
    assert.deepEqual(view, { id: 'my-view' });
  });
});

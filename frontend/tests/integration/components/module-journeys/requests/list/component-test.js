import { module, test } from 'qunit';
import { setOwner } from '@ember/application';
import { render, click, fillIn } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import { setProperties } from '@ember/object';
import { selectChoose } from 'ember-power-select/test-support/helpers';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import ViewListHelpers from 'freshservice/tests/pages/components/ui-components/common-module/view-list';
import ViewActions from 'freshservice/tests/pages/components/ui-components/common-module/view-actions';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { StubReactComponent, mountReactComponentForSelector } from 'freshservice/tests/lib/react-mfe-test-utils';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';

async function renderComponent(){
  await render(hbs`
   <UiComponents::AppToaster />
   <ModuleJourneys::Requests::List
    @modelParams	= {{this.model.params}}
    @modelView 		= {{this.model.view}}
    @updateIndexPage = {{this.updateIndexPage}}
   />`);
}

const STUB_CURRENT_USER = { privileges: ['view_journey_requests'], preferences: { journey_request_ui_preference: 'table', shortcuts_enabled: true } };

// TODO: Move to fixtures
const DEFAULT_FILTER = {
  "id": "all",
  "name": "All Journey Requests",
  "default": true,
  "query_hash": [
    {
      "condition": "created_at",
      "operator": "is_greater_than",
      "value": "six_months",
      "type": "default"
    }
  ],
  "user_id": 1,
  "changedAttributes": () => { return {} }
};

const IN_PROGRESS_FILTER = {
  "id": "in_progress",
  "name": "In Progress Journey Requests",
  "default": true,
  "query_hash": [
    {
      "condition": "status",
      "operator": "is_in",
      "value": [
        "1"
      ],
      "type": "default"
    },
    {
      "condition": "created_at",
      "operator": "with_in",
      "value": "six_months",
      "type": "default"
    }
  ],
  "user_id": 1,
  "changedAttributes": () => { return {} }
}

const DEFAULT_PARAMS = {
	default_query: undefined,
	order_by: 'created_at',
	order_type: 'desc',
	page: 1,
	per_page: 30,
	query_hash: undefined,
	view: 'all',
};

const SAMPLE_QUERY_HASH = [
	{ value: ['1'], condition: 'status', operator: 'is_in', type: 'default' },
	{ value: ['1'], condition: 'type', operator: 'is_in', type: 'default' },
	{ value: 'six_months', condition: 'created_at', operator: 'with_in', type: 'default' }
];

const SAMPLE_ADVANCED_QUERY_HASH = {
	all: [
		{
			condition: 'basic-filters',
			all: SAMPLE_QUERY_HASH
		}
	]
};

const filterSelectorId = REACT_COMPONENTS_MAP.journeys.journey_requests_filter.selectorId;

module('Integration | Component | module-journeys/requests/list', function (hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

  hooks.beforeEach(async function(){
    stubCurrentUser(STUB_CURRENT_USER);

    setProperties(this, { 
      model: {params: DEFAULT_PARAMS, view: DEFAULT_FILTER},
      updateIndexPage: () => {},
    });
	});

  hooks.afterEach(function() {
    if (this.reactComponentStub) {
      this.reactComponentStub.restore();
    }
  });

  test('Journey requests list rendered', async function(assert) {
    await this.server.createList('journey-request', 4);
    await renderComponent();
    assert.dom('.journey-requests-list-table tbody tr').exists({ count: 4 });
    const href = document.querySelector('.journey-requests-list-table .cell_default_title_item .subject-cell').getAttribute('href');
    const first = this.server.schema.journeyRequests.first();
    
    assert.ok(href.includes(`/a/journeys/requests/${first.id}`), 'Journey request first row first column has link to journey request show page.');
  });

  test('When filters are applied POST call is made', async function(assert) {
    assert.expect(2);
    await this.server.createList('journey-request', 4, { journey_type_id: 1});
    await this.server.createList('journey-request', 3, { journey_type_id: 2});

    this.server.post('api/_/journeys/requests/list', (_schema, reqeust) => {
      assert.ok(true, 'POST call made with query_hash');
      const requestBody = JSON.parse(reqeust.requestBody);
      assert.deepEqual(requestBody.query_hash, [{ condition: 'type', operator: 'is_in', value: [2], type: "default" }], 'POST call made with correct query_hash');
    });
    // When clicking on filter submit, updateIndexPage is called
    // updateIndexPage does transitionTo the index page, which effectively rerenders the component.
    // So, stubbing the updateIndexPage function to just render the component again.
    this.updateIndexPage = renderComponent;

    await renderComponent();

    await selectChoose('[data-test-field-name="type"] .ember-power-select-trigger', 'Offboarding');
    await click('[data-test-id="view-query-form-submit"]');

    // This is needed as query_hash is stored in module service (ultimately in session storage) 
    // need to be cleared to avoid query_hash cascading to next cases
    const jrService = this.owner.lookup('service:journey-requests');
    jrService.set('viewQueryHash', null);
  });

  test('Bulk action and inline assignement are not available for view only privilege', async function(assert) {
    await this.server.createList('journey-request', 4);

    await renderComponent();

    assert.dom('.journey-requests-list-table .cell_check_box_item').doesNotExist('Bulk action checkbox is not rendered');
    assert.dom('.journey-requests-list-table .cell_default_owner_item .ember-basic-dropdown').doesNotExist('Inline assignment dropdown is not rendered');
  });

  test('Able to assign requests inline with edit privilege', async function(assert) {
    stubCurrentUser({ 
      ...STUB_CURRENT_USER, 
      privileges: ['view_journey_requests', 'edit_journey_requests'],
      userData: { privileged_workspaces: { 
        edit_journey_requests: [1, 11, 9, 12] 
      } }
    });

    await this.server.createList('journey-request', 4);
    await renderComponent();

    assert.dom('.journey-requests-list-table .cell_default_owner_item .ember-basic-dropdown').exists('Inline assignment dropdown is rendered');

    await click('.journey-requests-list-table .cell_default_owner_item .ember-basic-dropdown-trigger');
    const agentItems = document.querySelectorAll('#agent-tab-id .agent-group-item');
    await click(agentItems[1]);
    assert.dom('.journey-requests-list-table .cell_default_owner_item').containsText('Agent One');

    // assert for none assignment.
  });

  test('Able to bulk assign requests with edit privilege', async function(assert) {
    stubCurrentUser({ 
      ...STUB_CURRENT_USER, 
      privileges: ['view_journey_requests', 'edit_journey_requests'],
      userData: { privileged_workspaces: { 
        edit_journey_requests: [8, 11, 9, 12] 
      } }
    });

    await this.server.createList('journey-request', 4);
    await renderComponent();

    assert.dom('.journey-requests-list-table .cell_check_box_item').exists('Bulk action checkbox rendered');

    await click('.journey-requests-list-table .cell_check_box_item input[type="checkbox"]');
    assert.dom('#bulk-actions-toolbar [data-test-id="agent-group"]').exists('Bulk assign btn is available.');
    assert.dom('#bulk-actions-toolbar [data-test-id="cancel-btn"]').doesNotExist('Bulk cancel btn is not available.');
    assert.dom('#bulk-actions-toolbar [data-test-id="delete-btn"]').doesNotExist('Bulk delete btn is not available.');

    // await click('#bulk-actions-toolbar [data-test-id="agent-group"] .ember-basic-dropdown-trigger');
    // await click('.ember-basic-dropdown-content #group-tab-id .agent-group-item:nth-of-type(1)');
    // await click('.nested-agent-group-content .agent-group-item:nth-of-type(2)');
    // assert.dom('.journey-requests-list-table .cell_default_owner_item').containsText('Capacity Management Team / Thomas');
  });

  test('Empty states are shown properly', async function(assert) {
    // rendering all requests view
    await renderComponent();
    
    assert.dom('[data-test-id="list-empty-state-msg"] .empty-state-msg').containsText('t:fs.journeys.journey_requests.empty_state.all_view:()');
    const createLink = document.querySelector('[data-test-id="initiate-journey-request"]').getAttribute('href');
    assert.ok(createLink.includes('/support/journeys'));

    const inProgressParams = {
      ...DEFAULT_PARAMS,
      view: 'in_progress'
    }
    this.model.params = inProgressParams;
    this.model.view = IN_PROGRESS_FILTER;

    // rendering in progress requests view
    await renderComponent();

    assert.dom('[data-test-id="list-empty-state-msg"] .empty-state-msg').containsText('t:fs.journeys.journey_requests.empty_state.current_view:()');
    const allViewLinkCurrentView = document.querySelector('[data-test-id="all-view-link-current-view"]').getAttribute('href');
    assert.ok(allViewLinkCurrentView.includes('/a/journeys/requests/view/all'));

    inProgressParams.query_hash = "[{\"value\":[2],\"condition\":\"type\",\"operator\":\"is_in\",\"type\":\"default\"}]";
    this.model.params = inProgressParams;
    
    // rendering in progress requests view with filter
    await renderComponent();

    assert.dom('[data-test-id="list-empty-state-msg"] .empty-state-msg').containsText('t:fs.journeys.journey_requests.empty_state.filter_applied:()');
    const allViewLinkFilterApplied = document.querySelector('[data-test-id="all-view-link-filter-applied"]').getAttribute('href');
    assert.ok(allViewLinkFilterApplied.includes('/a/journeys/requests/view/all'));
  });

  test('Save as creates custom view when esm_jr_contextual_fields flag is off', async function(assert) {
    assert.expect(8);
    stubCurrentAccount({ temp_features: [] });
    stubCurrentUser({
      ...STUB_CURRENT_USER,
      privileges: ['view_journey_requests', 'manage_agents'],
      isAdmin: true
    });

    const store = this.owner.lookup('service:store');
    await store.query('journey-request-filter', {});

    const modelView = store.peekRecord('journey-request-filter', 'in_progress');
    modelView.set('queryHash', SAMPLE_QUERY_HASH);

    let postFiltersPayload;
    let postFiltersCallCount = 0;
    this.server.post('api/_/employee_journeys/requests/filters', (_schema, request) => {
      postFiltersCallCount++;
      postFiltersPayload = JSON.parse(request.requestBody);
      return new Response(201, {}, {
        journey_request_filter: {
          id: 25,
          name: postFiltersPayload.name,
          user_id: 1,
          default: false,
          visibility: String(postFiltersPayload.visibility),
          query_hash: postFiltersPayload.query_hash,
          order_by: postFiltersPayload.order_by || 'created_at',
          order_type: postFiltersPayload.order_type || 'desc'
        }
      });
    });

    setProperties(this, {
      model: {
        params: {...DEFAULT_PARAMS, view: 'in_progress', query_hash: JSON.stringify(SAMPLE_QUERY_HASH)},
        view: modelView
      },
      updateIndexPage: () => {}
    });

    const successFlashSpy = spyFlashMessage('success');
    await this.server.createList('journey-request', 2);
    await renderComponent();

    assert.dom('#view-action-save-as').exists('Save as button is present');

    await click('#view-action-save-as');
    assert.dom('.view-create-modal').exists('Save as modal dialog opened');

    await fillIn('.view-create-modal [data-test-field-name="name"] input', 'Custom filter');
    await click('.view-create-modal [data-test-field-name="visibility"] input[value="1"]');

    await click('.view-create-modal .form-button--submit');

    assert.equal(postFiltersCallCount, 1, 'POST filters API was called (not GET) when creating custom view');

    assert.deepEqual(
      postFiltersPayload.query_hash,
      SAMPLE_QUERY_HASH,
      'POST filters API receives query_hash in payload'
    );
    assert.equal(postFiltersPayload.name, 'Custom filter', 'POST filters API receives view name in payload');
    assert.equal(postFiltersPayload.visibility, 1, 'POST filters API receives visibility (All agents) in payload');
    assert.notOk(postFiltersPayload.advanced_query_hash, 'POST filters API does not send advanced_query_hash when using basic filters');

    assert.ok(
      successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.created')),
      'View created successfully toaster message is displayed'
    );
  });

  test('Save as creates custom view when esm_jr_contextual_fields flag is enabled', async function(assert) {
    assert.expect(7);
    this.reactComponentStub = new StubReactComponent();

    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({
      ...STUB_CURRENT_USER,
      privileges: ['view_journey_requests', 'manage_agents'],
      isAdmin: true
    });

    const store = this.owner.lookup('service:store');
    await store.query('journey-request-filter', {});

    const modelView = store.peekRecord('journey-request-filter', 'in_progress');
    modelView.set('queryHash', SAMPLE_QUERY_HASH);

    let postFiltersPayload;
    this.server.post('api/_/employee_journeys/requests/v2/filters', (_schema, request) => {
      postFiltersPayload = JSON.parse(request.requestBody);
      const filterData = postFiltersPayload.journey_request_filter || postFiltersPayload;
      return new Response(201, {}, {
        journey_request_filter: {
          id: 25,
          name: filterData.name,
          user_id: 1,
          default: false,
          visibility: String(filterData.visibility),
          query_hash: filterData.query_hash,
          order_by: filterData.order_by || 'created_at',
          order_type: filterData.order_type || 'desc'
        }
      });
    });

    setProperties(this, {
      model: {
        params: {...DEFAULT_PARAMS, view: 'in_progress', query_hash: JSON.stringify(SAMPLE_QUERY_HASH)},
        view: modelView
      },
      updateIndexPage: () => {}
    });

    const successFlashSpy = spyFlashMessage('success');
    await this.server.createList('journey-request', 2);
    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    assert.dom('#view-action-save-as').exists('Save as button is present');

    await click('#view-action-save-as');
    assert.dom('.view-create-modal').exists('Save as modal dialog opened');

    await fillIn('.view-create-modal [data-test-field-name="name"] input', 'Custom filter');
    await click('.view-create-modal [data-test-field-name="visibility"] input[value="1"]');

    await click('.view-create-modal .form-button--submit');

    const requestPayload = postFiltersPayload.journey_request_filter || postFiltersPayload;
    assert.deepEqual(
      requestPayload.query_hash,
      SAMPLE_QUERY_HASH,
      'POST filters API receives query_hash in payload'
    );
    assert.equal(requestPayload.name, 'Custom filter', 'POST filters API receives view name in payload');
    assert.equal(requestPayload.visibility, 1, 'POST filters API receives visibility (All agents) in payload');
    assert.notOk(requestPayload.advanced_query_hash, 'POST filters API does not send advanced_query_hash when using basic filters');

    assert.ok(
      successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.created')),
      'View created successfully toaster message is displayed'
    );
  });

  test('Save as creates custom view with advanced query hash when esm_jr_contextual_fields flag is enabled', async function(assert) {
    assert.expect(7);
    this.reactComponentStub = new StubReactComponent();

    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({
      ...STUB_CURRENT_USER,
      privileges: ['view_journey_requests', 'manage_agents'],
      isAdmin: true
    });

    const store = this.owner.lookup('service:store');
    const journeyRequestsService = this.owner.lookup('service:journey-requests');
    await store.query('journey-request-filter', {});
    const modelView = store.peekRecord('journey-request-filter', 'in_progress');
    modelView.set('advancedQueryHash', SAMPLE_ADVANCED_QUERY_HASH);
    modelView.set('queryHash', null);
    journeyRequestsService.viewAdvancedQueryHash = JSON.stringify(SAMPLE_ADVANCED_QUERY_HASH);

    setProperties(this, {
      model: {
        params: {
          ...DEFAULT_PARAMS,
          view: 'in_progress',
          query_hash: undefined,
          advanced_query_hash: JSON.stringify(SAMPLE_ADVANCED_QUERY_HASH)
        },
        view: modelView
      },
      updateIndexPage: () => {}
    });

    let postFiltersPayload;
    this.server.post('api/_/employee_journeys/requests/v2/filters', (_schema, request) => {
      postFiltersPayload = JSON.parse(request.requestBody);
      return new Response(201, {}, {
        journey_request_filter: {
          id: 25,
          name: postFiltersPayload.name,
          user_id: 1,
          default: false,
          visibility: String(postFiltersPayload.visibility),
          advanced_query_hash: postFiltersPayload.advanced_query_hash,
          order_by: postFiltersPayload.order_by || 'created_at',
          order_type: postFiltersPayload.order_type || 'desc'
        }
      });
    });

    const successFlashSpy = spyFlashMessage('success');
    await this.server.createList('journey-request', 2);
    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    assert.dom('#view-action-save-as').exists('Save as button is present');

    await click('#view-action-save-as');
    assert.dom('.view-create-modal').exists('Save as modal dialog opened');

    await fillIn('.view-create-modal [data-test-field-name="name"] input', 'Custom filter with advanced query hash');
    await click('.view-create-modal [data-test-field-name="visibility"] input[value="1"]');

    await click('.view-create-modal .form-button--submit');

    assert.deepEqual(
      postFiltersPayload.advanced_query_hash,
      SAMPLE_ADVANCED_QUERY_HASH,
      'POST filters API receives advanced_query_hash in payload'
    );
    assert.equal(postFiltersPayload.name, 'Custom filter with advanced query hash', 'POST filters API receives view name in payload');
    assert.equal(postFiltersPayload.visibility, 1, 'POST filters API receives visibility (All agents) in payload');
    assert.equal(postFiltersPayload.query_hash, null, 'POST filters API receives null query_hash when using advanced filters');

    assert.ok(
      successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.created')),
      'View created successfully toaster message is displayed'
    );

    journeyRequestsService.clearViewQueryHash();
  });

  test('Star view adds view to starred section and shows success toaster if esm_jr_contextual_fields flag is enabled', async function(assert) {
    assert.expect(9);
    this.reactComponentStub = new StubReactComponent();

    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({
      ...STUB_CURRENT_USER,
      privileges: ['view_journey_requests', 'manage_agents'],
      isAdmin: true,
      starred_journey_request_filters: []
    });

    const store = this.owner.lookup('service:store');
    await store.query('journey-request-filter', {});
    setProperties(this, {
      model: {
        params: { ...DEFAULT_PARAMS, view: 'in_progress' },
        view: store.peekRecord('journey-request-filter', 'in_progress')
      },
      updateIndexPage: () => {}
    });

    const successFlashSpy = spyFlashMessage('success');
    await this.server.createList('journey-request', 2);
    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    await ViewListHelpers.toggleMenu();

    assert.notOk(ViewListHelpers.isStarredListTitlePresent, 'Starred views title is not present before starring');

    const inProgressInUnstarred = ViewListHelpers.unstarredViewFilters.filterBy('id', 'in_progress');
    assert.equal(inProgressInUnstarred.length, 1, 'In Progress Journey Requests view is present in all views');
    assert.ok(ViewListHelpers.isUnstarredActiveItemBtnPresent, 'In Progress Journey Requests view has star button');
    assert
      .dom('[data-test-allview-id="in_progress"] .btn.star-view')
      .hasAttribute('aria-label', this.intl.t('fs.common.module_views.star_view'), 'Star button has star_view aria-label');
    await ViewListHelpers.clickUnstarredActiveItemStarBtn();

    assert.ok(
      successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.starred')),
      'View starred success toaster message is displayed'
    );

    assert.ok(ViewListHelpers.isStarredListTitlePresent, 'Starred views title is present after starring');
    const inProgressInStarred = ViewListHelpers.starredViewFilters.filterBy('id', 'in_progress');
    assert.equal(inProgressInStarred.length, 1, 'In Progress Journey Requests view is in starred section');
    assert.ok(ViewListHelpers.isStarredActiveItemPresent, 'In Progress Journey Requests view is active in starred section');
    assert
      .dom('[data-test-starredView-id="in_progress"] .btn.starred-view')
      .hasAttribute('aria-label', this.intl.t('fs.common.module_views.unstar_view'), 'Unstar button has unstar_view aria-label');
  });

  test('Unstar view removes view from starred section and shows success toaster if esm_jr_contextual_fields flag is enabled', async function(assert) {
    assert.expect(9);
    this.reactComponentStub = new StubReactComponent();

    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({
      ...STUB_CURRENT_USER,
      privileges: ['view_journey_requests', 'manage_agents'],
      isAdmin: true,
      starred_journey_request_filters: ['in_progress']
    });

    const store = this.owner.lookup('service:store');
    await store.query('journey-request-filter', {});
    setProperties(this, {
      model: {
        params: { ...DEFAULT_PARAMS, view: 'in_progress' },
        view: store.peekRecord('journey-request-filter', 'in_progress')
      },
      updateIndexPage: () => {}
    });

    const successFlashSpy = spyFlashMessage('success');
    await this.server.createList('journey-request', 2);
    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    await ViewListHelpers.toggleMenu();

    assert.ok(ViewListHelpers.isStarredListTitlePresent, 'Starred views title is present before unstarring');

    const inProgressInStarred = ViewListHelpers.starredViewFilters.filterBy('id', 'in_progress');
    assert.equal(inProgressInStarred.length, 1, 'In Progress Journey Requests view is in starred section');
    assert.ok(ViewListHelpers.isStarredActiveItemPresent, 'In Progress Journey Requests view is active in starred section');
    assert
      .dom('[data-test-starredView-id="in_progress"] .btn.starred-view')
      .hasAttribute('aria-label', this.intl.t('fs.common.module_views.unstar_view'), 'Unstar button has unstar_view aria-label');
    await ViewListHelpers.clickStarredActiveItemUnstarBtn();

    assert.ok(
      successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.unstarred')),
      'View unstarred success toaster message is displayed'
    );

    assert.notOk(ViewListHelpers.isStarredListTitlePresent, 'Starred views title is not present after unstarring');
    const inProgressInUnstarred = ViewListHelpers.unstarredViewFilters.filterBy('id', 'in_progress');
    assert.equal(inProgressInUnstarred.length, 1, 'In Progress Journey Requests view is in all views section');
    assert.ok(ViewListHelpers.isUnstarredActiveItemBtnPresent, 'In Progress Journey Requests view has star button');
    assert
      .dom('[data-test-allview-id="in_progress"] .btn.star-view')
      .hasAttribute('aria-label', this.intl.t('fs.common.module_views.star_view'), 'Star button has star_view aria-label');
  });

  test('Delete custom view removes it from view list and shows success toaster if esm_jr_contextual_fields flag is enabled', async function(assert) {
    assert.expect(5);
    this.reactComponentStub = new StubReactComponent();

    const customViewName = 'auto complete1';

    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({
      ...STUB_CURRENT_USER,
      privileges: ['view_journey_requests', 'manage_agents'],
      isAdmin: true,
      userId: 1,
      starred_journey_request_filters: []
    });

    const store = this.owner.lookup('service:store');
    await store.query('journey-request-filter', {});
    const customView = store.peekRecord('journey-request-filter', 24);
    setProperties(this, {
      model: {
        params: { ...DEFAULT_PARAMS, view: '24' },
        view: customView
      },
      updateIndexPage: (_, newView) => {
        setProperties(this, {
          model: {
            params: { ...DEFAULT_PARAMS, view: newView.id },
            view: store.peekRecord('journey-request-filter', newView.id)
          }
        });
      }
    });

    const successFlashSpy = spyFlashMessage('success');
    await this.server.createList('journey-request', 2);

    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    await ViewListHelpers.toggleMenu();
    assert.ok(ViewListHelpers.activeItemText.includes(customViewName), 'Correct view name is displayed in view list');
    const customViewInList = ViewListHelpers.unstarredViewFilters.filterBy('id', '24');
    assert.equal(customViewInList.length, 1, 'Custom view is present in All views list');

    await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.delete'));

    assert.dom('.view-action-delete-modal p').hasText(this.intl.t('fs.common.module_views.delete.confirm'), 'Delete modal confirmation text is displayed');

    await ViewActions.perform.deleteView();

    assert.ok(
      successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.deleted')),
      'View deleted success toaster message is displayed'
    );

    await ViewListHelpers.toggleMenu();
    const customViewAfterDelete = ViewListHelpers.unstarredViewFilters.filterBy('id', '24');
    assert.equal(customViewAfterDelete.length, 0, 'Custom view is not present in All views list after deletion');
  });

  test('Edit custom view with query hash updates view name and shows success toaster if esm_jr_contextual_fields flag is enabled', async function(assert) {
    assert.expect(3);
    this.reactComponentStub = new StubReactComponent();

    const customViewName = 'auto complete1';
    const modifiedViewName = `Modified - ${customViewName}`;
    const filterSelectorId = REACT_COMPONENTS_MAP.journeys.journey_requests_filter.selectorId;

    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({
      ...STUB_CURRENT_USER,
      privileges: ['view_journey_requests', 'manage_agents'],
      isAdmin: true,
      userId: 1,
      starred_journey_request_filters: []
    });

    const store = this.owner.lookup('service:store');
    await store.query('journey-request-filter', {});
    const customView = store.peekRecord('journey-request-filter', 24);
    setProperties(this, {
      model: {
        params: { ...DEFAULT_PARAMS, view: '24' },
        view: customView
      },
      updateIndexPage: () => {}
    });

    const successFlashSpy = spyFlashMessage('success');
    await this.server.createList('journey-request', 2);

    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    await ViewListHelpers.toggleMenu();
    assert.ok(ViewListHelpers.activeItemText.includes(customViewName), 'Correct view name is displayed in view list');

    await ViewListHelpers.toggleMenu();
    await FormFields.selectBasicDropdown('view-action-types', this.intl.t('fs.common.edit'));

    await fillIn('[data-test-field-name="name"] input', modifiedViewName);
    await click('#update-module-view-form-footer .btn-primary');

    assert.ok(
      successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.updated')),
      'View updated success toaster message is displayed'
    );

    await ViewListHelpers.toggleMenu();
    assert.ok(ViewListHelpers.activeItemText.includes(modifiedViewName), 'Modified view name is displayed in view list');
  });

  test('Save modified custom view with advanced query hash shows success toaster if esm_jr_contextual_fields flag is enabled', async function(assert) {
    assert.expect(2);
    this.reactComponentStub = new StubReactComponent();

    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({
      ...STUB_CURRENT_USER,
      privileges: ['view_journey_requests', 'manage_agents'],
      isAdmin: true,
      userId: 1
    });

    const store = this.owner.lookup('service:store');
    const journeyRequestsService = this.owner.lookup('service:journey-requests');
    await store.query('journey-request-filter', {});
    const customView = store.peekRecord('journey-request-filter', 24);
    customView.set('advancedQueryHash', SAMPLE_ADVANCED_QUERY_HASH);
    customView.set('queryHash', null);
    journeyRequestsService.viewAdvancedQueryHash = JSON.stringify(SAMPLE_ADVANCED_QUERY_HASH);

    setProperties(this, {
      model: {
        params: {
          ...DEFAULT_PARAMS,
          view: '24',
          query_hash: undefined,
          advanced_query_hash: JSON.stringify(SAMPLE_ADVANCED_QUERY_HASH)
        },
        view: customView
      },
      updateIndexPage: () => {}
    });

    const successFlashSpy = spyFlashMessage('success');
    await this.server.createList('journey-request', 2);

    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    assert.ok(ViewActions.perform.updateViewButtonExists, 'Save button is present for modified view');

    await ViewActions.perform.updateView();

    assert.ok(
      successFlashSpy.calledWithExactly(this.intl.t('fs.common.module_views.updated')),
      'View saved success toaster message is displayed'
    );

    journeyRequestsService.clearViewQueryHash();
  });

  test('Discard changes on custom view with modified advanced query hash restores edit and delete menu if esm_jr_contextual_fields flag is enabled', async function(assert) {
    assert.expect(7);
    this.reactComponentStub = new StubReactComponent();

    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({
      ...STUB_CURRENT_USER,
      privileges: ['view_journey_requests', 'manage_agents'],
      isAdmin: true,
      userId: 1
    });

    const store = this.owner.lookup('service:store');
    const journeyRequestsService = this.owner.lookup('service:journey-requests');
    await store.query('journey-request-filter', {});
    const customView = store.peekRecord('journey-request-filter', 24);
    customView.set('advancedQueryHash', SAMPLE_ADVANCED_QUERY_HASH);
    customView.set('queryHash', null);
    journeyRequestsService.viewAdvancedQueryHash = JSON.stringify(SAMPLE_ADVANCED_QUERY_HASH);

    setProperties(this, {
      model: {
        params: {
          ...DEFAULT_PARAMS,
          view: '24',
          query_hash: undefined,
          advanced_query_hash: JSON.stringify(SAMPLE_ADVANCED_QUERY_HASH)
        },
        view: customView
      },
      updateIndexPage: () => {}
    });

    await this.server.createList('journey-request', 2);

    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    assert.ok(ViewActions.perform.updateViewButtonExists, 'Save button is present for modified view');
    assert.equal(ViewActions.form.modifiedActionButtons, 3, 'Save, Save as and Discard buttons are present');

    await ViewActions.perform.discardChanges();

    assert.notOk(ViewActions.perform.updateViewButtonExists, 'Save button is not present after discard');
    assert.dom('#view-action-save-as').doesNotExist('Save as button is not present after discard');
    assert.dom('#view-action-discard').doesNotExist('Discard button is not present after discard');

    await click('[data-test-id="view-action-types"] .ember-basic-dropdown-trigger');
    assert.dom('#view-action-edit').exists('Edit menu option is present');
    assert.dom('#view-action-delete').exists('Delete menu option is present');

    journeyRequestsService.clearViewQueryHash();
  });

  test('onFilterSubmit with isReset true clicks the view-action-discard element when esm_jr_contextual_fields flag is enabled', async function (assert) {
    this.reactComponentStub = new StubReactComponent();

    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({ ...STUB_CURRENT_USER, privileges: ['view_journey_requests'] });

    const store = this.owner.lookup('service:store');
    await store.query('journey-request-filter', {});
    const modelView = store.peekRecord('journey-request-filter', 'all');

    setProperties(this, {
      model: { params: DEFAULT_PARAMS, view: modelView },
      updateIndexPage: () => {}
    });

    await this.server.createList('journey-request', 2);
    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    const sinon = getSinonContext();
    const discardButton = document.createElement('button');
    discardButton.id = 'view-action-discard';
    document.body.appendChild(discardButton);
    const clickSpy = sinon.spy(discardButton, 'click');

    const { onSubmit } = this.reactComponentStub.capturedProps;
    onSubmit(undefined, true);

    assert.ok(clickSpy.calledOnce, '#view-action-discard is clicked when isReset is true');

    document.body.removeChild(discardButton);
  });

  test('onFilterSubmit with isReset false calls viewQueryFormCallback with queryHash and options.advanced when esm_jr_contextual_fields flag is enabled', async function (assert) {
    assert.expect(2);
    this.reactComponentStub = new StubReactComponent();

    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({ ...STUB_CURRENT_USER, privileges: ['view_journey_requests'] });

    const store = this.owner.lookup('service:store');
    await store.query('journey-request-filter', {});
    const modelView = store.peekRecord('journey-request-filter', 'all');

    const sinon = getSinonContext();
    const viewQueryFormCallbackSpy = sinon.spy();

    const BaseListComponent = this.owner.factoryFor('component:module-journeys/requests/list').class;
    const ListWithSpy = class extends BaseListComponent {
      viewQueryFormCallback(queryHash, fromAdvancedViewQueryComp) {
        viewQueryFormCallbackSpy(queryHash, fromAdvancedViewQueryComp);
        // Do not call real impl here; test only asserts that viewQueryFormCallback was invoked with correct args
      }
    };
    this.owner.unregister('component:module-journeys/requests/list');
    this.owner.register('component:module-journeys/requests/list', ListWithSpy);

    setProperties(this, {
      model: { params: DEFAULT_PARAMS, view: modelView },
      updateIndexPage: () => {}
    });

    await this.server.createList('journey-request', 2);
    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    const { onSubmit } = this.reactComponentStub.capturedProps;
    const queryHash = [{ condition: 'status', operator: 'is_in', value: ['1'], type: 'default' }];

    onSubmit(queryHash, false, { advanced: true });

    assert.ok(viewQueryFormCallbackSpy.calledOnce, 'viewQueryFormCallback is called once');
    assert.deepEqual(
      viewQueryFormCallbackSpy.firstCall.args,
      [queryHash, true],
      'viewQueryFormCallback is called with queryHash and options.advanced'
    );
  });

  test('viewInfo has queryHash null when modelParams.advanced_query_hash is set (esm_jr_contextual_fields)', async function (assert) {
    this.reactComponentStub = new StubReactComponent();
    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({ ...STUB_CURRENT_USER, privileges: ['view_journey_requests'] });

    const store = this.owner.lookup('service:store');
    await store.query('journey-request-filter', {});
    const modelView = store.peekRecord('journey-request-filter', 'all');
    modelView.set('advancedQueryHash', SAMPLE_ADVANCED_QUERY_HASH);
    modelView.set('queryHash', SAMPLE_QUERY_HASH);

    setProperties(this, {
      model: {
        params: {
          ...DEFAULT_PARAMS,
          advanced_query_hash: JSON.stringify(SAMPLE_ADVANCED_QUERY_HASH),
          query_hash: undefined
        },
        view: modelView
      },
      updateIndexPage: () => {}
    });

    await this.server.createList('journey-request', 2);
    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    const viewInfo = this.reactComponentStub.capturedProps.viewInfo;
    assert.strictEqual(viewInfo.queryHash, null, 'selectedViewInfo sets queryHash to null when advanced_query_hash is in params');
    assert.deepEqual(viewInfo.advancedQueryHash, SAMPLE_ADVANCED_QUERY_HASH, 'selectedViewInfo keeps advancedQueryHash when advanced_query_hash is in params');
  });

  test('viewInfo has advancedQueryHash null when modelParams.query_hash is set (esm_jr_contextual_fields)', async function (assert) {
    this.reactComponentStub = new StubReactComponent();
    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({ ...STUB_CURRENT_USER, privileges: ['view_journey_requests'] });

    const store = this.owner.lookup('service:store');
    await store.query('journey-request-filter', {});
    const modelView = store.peekRecord('journey-request-filter', 'all');
    modelView.set('advancedQueryHash', SAMPLE_ADVANCED_QUERY_HASH);
    modelView.set('queryHash', SAMPLE_QUERY_HASH);

    setProperties(this, {
      model: {
        params: {
          ...DEFAULT_PARAMS,
          query_hash: JSON.stringify(SAMPLE_QUERY_HASH),
          advanced_query_hash: undefined
        },
        view: modelView
      },
      updateIndexPage: () => {}
    });

    await this.server.createList('journey-request', 2);
    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    const viewInfo = this.reactComponentStub.capturedProps.viewInfo;
    assert.strictEqual(viewInfo.advancedQueryHash, null, 'selectedViewInfo sets advancedQueryHash to null when query_hash is in params');
    assert.deepEqual(viewInfo.queryHash, SAMPLE_QUERY_HASH, 'selectedViewInfo keeps queryHash when query_hash is in params');
  });

  test('viewInfo includes is_dirty and view model fields from toJSON (esm_jr_contextual_fields)', async function (assert) {
    this.reactComponentStub = new StubReactComponent();
    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    stubCurrentUser({ ...STUB_CURRENT_USER, privileges: ['view_journey_requests'] });

    const store = this.owner.lookup('service:store');
    await store.query('journey-request-filter', {});
    const modelView = store.peekRecord('journey-request-filter', 'all');
    modelView.set('advancedQueryHash', SAMPLE_ADVANCED_QUERY_HASH);

    setProperties(this, {
      model: { params: DEFAULT_PARAMS, view: modelView },
      updateIndexPage: () => {}
    });

    await this.server.createList('journey-request', 2);
    await renderComponent();
    await mountReactComponentForSelector(filterSelectorId);

    const viewInfo = this.reactComponentStub.capturedProps.viewInfo;
    assert.true(viewInfo.is_dirty, 'selectedViewInfo sets is_dirty true when view has dirty attributes (e.g. modified advancedQueryHash)');
    assert.ok('name' in viewInfo, 'selectedViewInfo spreads view model toJSON() fields');
  });

  test('selectedViewInfo returns empty object when modelView is null', async function (assert) {
    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    const ComponentClass = this.owner.factoryFor('component:module-journeys/requests/list').class;
    const instance = Object.create(ComponentClass.prototype);
    setOwner(instance, this.owner);
    instance.args = { modelView: null, modelParams: DEFAULT_PARAMS };
    assert.deepEqual(instance.selectedViewInfo, {}, 'selectedViewInfo returns {} when modelView is falsy');
  });
});
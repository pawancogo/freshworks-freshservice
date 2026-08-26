import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { click ,render, find, fillIn, triggerEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import Service from '@ember/service';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { triggerKeyDown } from 'ember-keyboard';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { TABLE_CONFIG } from 'freshservice/constants/clients/locations-table-config';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';


const TEST_ACCOUNT = {
  accountData: {
    mode: 'msp'
  },
  features: []
};

const TEST_USER = {
  isAdmin: true,
  preferences: { task_ui_preference: 'table', shortcuts_enabled: true },
  privileges: [
    'manage_clients',
		'manage_locations'
	]
};

class RouterStub extends Service {
	currentRoute = {
		params: {
			client_id: 2
		},
		queryParams: {
			order_by: 'name',
			order_type: 'desc',
			per_page: 10,
			page: 1
		}
	};
	transitionTo(queryParams) {
		this.queryParams = queryParams;
	}
}

async function renderComponent() {
	await render(hbs`
  <div>
   <div id="rigth-quick-actions"></div>
   <ModuleClients::Details::Locations
    @clickImport={{this.clickImport}}
		@openExportModal={{this.openExportModal}}
   />
 </div>`
	);
}

module('Integration | Component | module-clients | details | locations', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
  setupMirage(hooks);

	hooks.beforeEach(async function () {
    stubCurrentAccount(TEST_ACCOUNT);
    this.currentAccount = this.owner.lookup('service:current-account');
    this.currentAccount.msp = true;
    stubCurrentUser(TEST_USER);
		// Register the stubbed service
		this.owner.unregister('service:router');
		this.owner.register('service:router', RouterStub);
		this.set('router', this.owner.lookup('service:router'));
    this.set('clickImport', sinon.spy());
    this.set('openExportModal', sinon.spy());
	});

  test('MSP_ENV: it renders', async function(assert) {    
    assert.expect(2);
    this.server.loadFixtures('locations');
    await renderComponent();

    assert.dom('.client-details-container').exists('')
		 .hasTagName('div');
  });

  test('MSP_ENV: should paginate to next page', async function(assert) {
    assert.expect(1);
    const locationsMockSpy = sinon.spy();
    this.server.loadFixtures('locations');
    await renderComponent();

    const LOCATIONS_MOCK_DATA = this.server.db.locations;
		this.server.get('/api/_/locations', (schema, request) => {
      locationsMockSpy(request.queryParams);
      assert.equal(request.queryParams.page, 2, `next page: ${request.queryParams.page} has been called`);
			return LOCATIONS_MOCK_DATA;
		});
    await click('.client-details-container #top-pagination-next');

  });

    test('MSP_ENV: should paginate to first page if invalid page number provided', async function (assert) {
      assert.expect(3);
      this.server.loadFixtures('requesters');
      // Register the stubbed service
      this.owner.unregister('service:router');
      class RouterStubNew extends RouterStub {
        constructor() {
          super();
          this.currentRoute.queryParams.page = 100;
        }
      }
      this.owner.register('service:router', RouterStubNew);
      this.set('router', this.owner.lookup('service:router'));
      let firstPageCalled = false;
      this.server.get('/api/_/locations', (schema, request) => {
        if (request.queryParams.page === '1') {
          firstPageCalled = true;
        }
        assert.ok(`page number: ${request.queryParams.page} has been called`);
        return { locations: this.server.db.locations, meta: { total_items: 5, total_pages: 2, current_page: 2 } };
      });
      await renderComponent();
      assert.true(firstPageCalled, 'first page api called when invalid page number provided');
    });

  test('MSP_ENV: should open add location modal', async function(assert) {
    assert.expect(3);
    this.server.loadFixtures('locations');
    // Act
    await renderComponent();

    await click('[data-test-id="add-location-btn"]');
    assert.dom('.client-location-add-modal').exists();

    await click('[data-test-id="add-location-btn"]');
    assert.dom('.client-location-add-modal').exists();
    await fillIn('[data-test-field-name="name"] input', 'HQ chennai');
    await fillIn('[data-test-field-name="addressline"] textarea', 'Perungudi, chennai');
    await fillIn('[data-test-field-name="country"] input', 'india');
    await click('.client-location-add-modal .ember-modal-close');
    assert.dom('.client-location-add-modal').doesNotExist();
  });

  test('MSP_ENV: should delete location', async function(assert) {
    assert.expect(1);
    this.server.loadFixtures('locations');
    // Act
    await renderComponent();
    this.server.delete('/api/_/locations/1', () => {
      assert.ok('location deleted succesfully');
			return LOCATIONS_MOCK_DATA;
		});
    const LOCATIONS_MOCK_DATA = this.server.db.locations;
    await click('.cell_default_more_options_item .more-options-trigger');
    await click('[data-test-id="delete-location"]');
    await click('[data-test-id="modal-submit"]');
  });

  test('MSP_ENV: should test Keyboard shortcuts on table for next page', async function(assert) {
    assert.expect(4);
    TABLE_CONFIG.PER_PAGE = 5;
    this.server.loadFixtures('locations');
    await renderComponent();
    assert.dom('table tbody tr:nth-of-type(1)').hasClass('highlight-marker', 'first row in table is by default highlighted');
    await triggerKeyDown('ArrowDown');
    assert.dom('table tbody tr:nth-of-type(1)').hasNoClass('highlight-marker', 'first highlight removed after arrowdown');
    assert.dom('table tbody tr:nth-of-type(2)').hasClass('highlight-marker', 'second row is highlighted on arraowdown press');
    const LOCATIONS_MOCK_DATA = this.server.db.locations;
		this.server.get('/api/_/locations', (schema, request) => {
      assert.equal(request.queryParams.page, 2, `next page rendered`);
			return LOCATIONS_MOCK_DATA;
		});
    await triggerKeyDown('Enter');
    await triggerKeyDown('Alt+ArrowRight');
  });

  test('MSP_ENV: should test Keyboard shortcuts on table for prev page', async function(assert) {
    assert.expect(4);
    TABLE_CONFIG.PER_PAGE = 5;
    this.server.loadFixtures('locations');

		class RouterStubNew extends RouterStub {
			constructor() {
				super();
				this.currentRoute.queryParams.page = 2;
			}
		}
		// Register the stubbed service
		this.owner.unregister('service:router');
    this.owner.register('service:router', RouterStubNew);
    this.set('router', this.owner.lookup('service:router'));

    await renderComponent();
    assert.dom('table tbody tr:nth-of-type(1)').hasClass('highlight-marker', 'first row in table is by default highlighted');
    await triggerKeyDown('ArrowDown');
    assert.dom('table tbody tr:nth-of-type(1)').hasNoClass('highlight-marker', 'first highlight removed after arrowdown');
    assert.dom('table tbody tr:nth-of-type(2)').hasClass('highlight-marker', 'second row is highlighted on arraowdown press');
    const LOCATIONS_MOCK_DATA = this.server.db.locations;
		this.server.get('/api/_/locations', (schema, request) => {
      assert.equal(request.queryParams.page, 1, `next page rendered`);
			return LOCATIONS_MOCK_DATA;
		});
    await triggerKeyDown('Alt+ArrowLeft');
  });

  test('MSP_ENV: should display location details', async function(assert) {
    assert.expect(1)
    this.server.loadFixtures('locations');
    const spy = sinon.spy();
    this.set('updateSelectedItem', spy);
    this.set('selectedItem', 1);
    this.set('parentModel', {id: 2});
    // Act
    await render(hbs`
     <ModuleClients::Details::Locations 
      @parentModel={{this.parentModel}}
      @selectedItem={{this.selectedItem}}
      @updateSelectedItem={{this.updateSelectedItem}}
    />`
    );
    await triggerKeyDown('Enter');
    assert.dom('.location-details').exists();
  });

  test('MSP_ENV: should update model', async function(assert) {
    assert.expect(4);
    const successFlash = spyFlashMessage('success');
    const errorFlash = spyFlashMessage('danger');
    this.server.loadFixtures('locations');
    await renderComponent();
    await click('[data-test-id="add-location-btn"]');
    assert.dom('.client-location-add-modal').exists();
    await fillIn('[data-test-field-name="name"] input', 'HQ chennai');
    await fillIn('[data-test-field-name="addressline"] textarea', 'Perungudi, chennai');
    await fillIn('[data-test-field-name="country"] input', 'india');
    await click('[data-test-id="modal-submit"]');
    assert.ok(successFlash.calledOnce);
    //error
    const ERROR_RES = {
      'description' : 'Update failed',
      'errors' : [ {
        'field': 'name',
        'message': '{\'error\':\'The Department name already exists\'}',
        'code': 'duplicate_value'
      }]
    };
    this.server.post('/api/_/locations', () => (ERROR_RES), 400);
    await click('[data-test-id="add-location-btn"]');
    assert.dom('.client-location-add-modal').exists();
    await fillIn('[data-test-field-name="name"] input', 'HQ chennai');
    await click('[data-test-id="modal-submit"]');
    assert.ok(errorFlash.calledOnce);
  });

  test('MSP_ENV: should search for locations', async function(assert) {
    assert.expect(4);
    this.server.loadFixtures('locations');
    await renderComponent();
		const LOCATIONS_MOCK_DATA = this.server.db.locations;

    this.server.get('/api/_/locations/es_search', (schema, request) => {
      assert.equal(request.queryParams.q, 'test', `search queryparam q passed with value ${request.queryParams.q}`);
			return LOCATIONS_MOCK_DATA;
		});
    let searchBox = '.location-search-section input';
    await fillIn(searchBox, 'test');
		await triggerEvent(searchBox, 'keyup');
    this.server.get('/api/_/locations/es_search', (schema, request) => {
      assert.equal(request.queryParams.q, 'test', `search queryparam q passed with value ${request.queryParams.q}`);
			return LOCATIONS_MOCK_DATA;
		});
    await click('.location-search-section .search-clear');
    assert.equal(find(searchBox).value, '', 'search text cleared');
    this.server.get('/api/_/locations/es_search', (schema, request) => {
      assert.equal(request.queryParams.q, 'Bangalore', `search queryparam q passed with value ${request.queryParams.q}`);
			return { locations: [], meta: { total_items: 0 } };
		});
    await fillIn(searchBox, 'Bangalore');
    await triggerEvent(searchBox, 'keyup');
    await assert.dom('img[data-test-id="no-search-results"]').exists('no result displayed');
  });

  test('MSP_ENV: locations search manual clear', async function(assert) {
    assert.expect(2);
    this.server.loadFixtures('locations');
    await renderComponent();
		const LOCATIONS_MOCK_DATA = this.server.db.locations;

    this.server.get('/api/_/locations/es_search', (schema, request) => {
      assert.equal(request.queryParams.q, 'test', `search queryparam q passed with value ${request.queryParams.q}`);
			return LOCATIONS_MOCK_DATA;
		});
    let searchBox = '.location-search-section input';
    await fillIn(searchBox, 'test');
		await triggerEvent(searchBox, 'keyup');
    this.server.get('/api/_/locations/es_search', (schema, request) => {
      assert.equal(request.queryParams.q, 'test', `search queryparam q passed with value ${request.queryParams.q}`);
			return LOCATIONS_MOCK_DATA;
		});
    await fillIn(searchBox, 't');
		await triggerEvent(searchBox, 'keyup');
    await fillIn(searchBox, '');
		await triggerEvent(searchBox, 'keyup');
    assert.equal(find(searchBox).value, '', 'search text cleared');
  });

  test('MSP_ENV: table sort should trigger api', async function(assert) {
    assert.expect(1);
    this.server.loadFixtures('locations');
    await renderComponent();
    
    this.server.get('/api/_/locations', () => {
      assert.ok(`table sort header triggers api again`);
			return this.server.db.locations;
		});
    await click('[data-name="name"]');
  });

  test('MSP_ENV: should call locations api comming directly from details screen', async function(assert) {
    assert.expect(2);
    this.server.loadFixtures('locations');
    this.server.get('/api/_/locations', () => {
      assert.ok('departments list api call triggered');
			return this.server.db.locations;
		});

		await render(hbs`<div>
			<div id="rigth-quick-actions"></div>
			<ModuleClients::Details::Locations @selectedItem={{1}}/>
		</div>`
		);
    assert.dom('.location-details').exists();
    await click('.header-action-left.btn-link');
  });
});

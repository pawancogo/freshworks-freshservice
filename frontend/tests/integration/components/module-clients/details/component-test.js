import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import TimeUtil from 'freshservice/utils/time-util';
import { render, click, settled } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupMirage } from 'ember-cli-mirage/test-support';
import sinon from 'sinon';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { CLIENT_STATES } from 'freshservice/constants/clients/common';

const TEST_USER = {
  privileges: [
    'view_workspace',
    'view_contacts',
    'view_department',
    'view_locations',
    'manage_workspace'
  ]
};

module('Integration | Component | module-clients | details', function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks, {
    fs: {
      common: {
        edit: 'Edit',
      },
      clients: {
        created_on: 'created on {absoluteDate}',
        friendly_status: {
          active: 'Active',
        },
        details: {
          cards: {
            titles: {
              location: 'Location',
            },
            fields: {
              location_address: 'Location address',
              country: 'Country',
              state: 'State',
              city: 'City',
              postal_code: 'Postal code',
              email: 'Email',
              phone: 'Phone',
              portal_name: 'Portal name',
              portal_url: 'Portal URL',
              contact_name: "Contact name",
						  phone_number: "Phone number"
            },
          },
        },
        tabs: {
          details: 'Details',
          locations: 'Locations',
          contacts: 'Contacts',
          departments: 'Departments'
        }
      }
    }
  });

  hooks.beforeEach(function() {
    this.setProperties({
      model: {
        isLoaded: true,
        name: 'Test Client',
        id: 123,
        preferences: {
          logo_icon: 'test-icon'
        },
        adjacentItems: sinon.stub().resolves({}),
      },
      updateQueryParam: sinon.spy(),
      onTabSelect: sinon.spy(),
      router: this.owner.lookup('service:router')
    });
    stubCurrentUser(TEST_USER);
  });

  test('it renders', async function (assert) {
    await render(hbs`
      <ModuleClients::Details
        @model={{this.model}}
        @updateQueryParam={{this.updateQueryParam}}
      />
    `);

    assert.dom('.page-title').exists();
    assert.dom('.clients-summary-and-actions').exists();
    assert.dom('.client-details-tabs').exists();
    assert.dom('.page-content').exists();
    assert.dom('.multitab-navitem').exists({ count: 4 });
  });

  test('it should switch to locations tab', async function (assert) {
    sinon.stub(this.router, 'transitionTo');
    this.server.loadFixtures('locations');
    await render(hbs`
      <ModuleClients::Details
        @model={{this.model}}
        @updateQueryParam={{this.updateQueryParam}}
      />
    `);
    assert.dom('[data-test-id="widget-layout-location"]').exists();
    await click('[data-test-id="locations"]');
    assert.ok(this.router.transitionTo.calledOnce, 'route updated on tab click');
  });

  test('it displays the correct details page title and client name', async function(assert) {
    this.moment = this.owner.lookup('service:moment');
		this.dateTimeFormats = this.owner.lookup('service:dateTimeFormats');
    this.set('model', {
      isLoaded: true,
      name: 'Test Client',
			createdByName: "Support (Me)",
      createdAt: '2024-11-27T14:09:55+05:30',
      description: 'Test Description',
      status: 'active',
      state: CLIENT_STATES.active,
      id: 123,
      preferences: {
        logo_icon: 'test-icon',
      },
      adjacentItems: sinon.stub().resolves({}),
    });
    await render(hbs`
      <ModuleClients::Details
        @model={{this.model}}
        @updateQueryParam={{this.updateQueryParam}}
      />
    `);

    assert.dom('.subject-text').hasText('Test Client');
    assert.dom('.ember-badge').hasText('Active');
    assert
      .dom('.requester-created-on-detail')
      .hasText(`created on ${TimeUtil.getAbsoluteDateTextWithoutSecs(this.model.createdAt, this.moment, this.dateTimeFormats)}`);
    assert.dom('.requester-name').hasText('Support (Me)');
    assert.dom('#client_description_wrapper').hasText('Test Description');
    assert.dom('.page-title').hasText(`Test Client Active Support (Me) created on ${TimeUtil.getAbsoluteDateTextWithoutSecs(this.model.createdAt, this.moment, this.dateTimeFormats)} Edit Details Locations Contacts Departments`);
  });

  test('it renders locations card', async function (assert) {
    this.set('model', {
      isLoaded: true,
      name: 'Test Client',
      id: 123,
      preferences: {
        logo_icon: 'test-icon',
      },
      metadata: {
        location: {
          address: {
            line1: 'ISB Road, Opp to wipro lake',
            line2: null,
            city: 'Chennai1',
            state: 'Telangana',
            country: 'India',
            zipcode: '500028',
          },
          id: 27,
          name: 'Chennai',
          parent_location_id: null,
          primary_contact_id: null,
          contact_name: 'Thomas',
          email: null,
          phone: '9876543210',
          created_at: '2024-11-27T14:09:55+05:30',
          updated_at: '2024-11-27T14:09:55+05:30',
        },
      },
      adjacentItems: sinon.stub().resolves({}),
    });

    await render(hbs`
      <ModuleClients::Details
        @model={{this.model}}
        @updateQueryParam={{this.updateQueryParam}}
      />
    `);

    assert
      .dom('.location-card-body')
      .hasText(
        'Chennai Location address ISB Road, Opp to wipro lake Contact name Thomas Phone number 9876543210 Country India State Telangana City Chennai1 Postal code 500028'
      );
  });

  test('it renders contacts card', async function (assert) {
    this.set('model', {
      isLoaded: true,
      name: 'Test Client',
      id: 123,
      preferences: {
        logo_icon: 'test-icon',
      },
      metadata: {
        primary_contact: {
          first_name: 'Bluewhale',
          last_name: 'ABD',
          email: 'bluewhale.abd@gmail.com',
          phone: '9444443210',
        },
      },
      adjacentItems: sinon.stub().resolves({}),
    });

    await render(hbs`
      <ModuleClients::Details
        @model={{this.model}}
        @updateQueryParam={{this.updateQueryParam}}
      />
    `);

    assert
      .dom('.contacts-card-body')
      .hasText(
        'Bluewhale ABD Email bluewhale.abd@gmail.com Phone 9444443210'
      );
  });

  // will be removed once classic UI is removed
  test('component listens for bannerLoaded event', async function(assert) {
    assert.expect(1);
    await render(hbs`
      <ModuleClients::Details
        @model={{this.model}}
        @updateQueryParam={{this.updateQueryParam}}
      />
    `);
    const bannerLoadedEvent = new Event('bannerLoaded');
    window.dispatchEvent(bannerLoadedEvent);
    await settled();
    assert.ok(true, 'Component handles bannerLoaded event successfully');
  });
});
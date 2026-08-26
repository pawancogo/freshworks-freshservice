import ENV from 'freshservice/config/environment';
import Service from '@ember/service';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { resolve } from 'rsvp';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupRenderingTest } from 'ember-qunit';
import { module, test } from 'qunit';
import { selectSearch } from 'ember-power-select/test-support';

const EMPTY_USER_STATE = {
  "users": [],
  "meta": {
    "total_pages": 1,
    "total": 0,
    "page": 1
  },
  json: function () {
    return {
      "users": [],
      "body": {
        "projects": []
      },
      "meta": {
        "total_pages": 1,
        "total": 0,
        "page": 1
      }
    }
  }
}
const EMPTY_MOCK_RESPONSE = {
  json: () => EMPTY_USER_STATE,
  ...EMPTY_USER_STATE
}

const MOCK_FETCH_SERVICE = Service.extend({
  request(path, options) {

    let response = null;
    this.setProperties({
      path,
      options
    });
    if (path === '/itil/members/suggest?q=Agent') {
      response = EMPTY_MOCK_RESPONSE;
    }
    else if (path === '/itil/members/suggest?q=') {
      response = EMPTY_MOCK_RESPONSE;
    }
    else if (path === '/api/_/freshrelease/settings/suggest_my_projects?placeholder[query]=New') {
      response = EMPTY_MOCK_RESPONSE;
    }
    else {
      response = {
        data: [],
        has_next: false
      }
    }
    return resolve(response);
  },
  json() {
    return [];
  },
  host: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/` : '/api/_/'
})
const PROJECT_MOCK_DATA = [
  {
    "id": 1,
    "name": "New application rollout (sample project)",
    "key": "NARSP",
    "description": null,
    "start_date": "2022-03-24T18:30:00.000Z",
    "end_date": "2022-04-25T18:29:59.000Z",
    "progress": {
      "todo": 11,
      "in_progress": 0,
      "done": 0
    },
    "created_at": "2022-03-25T10:28:10.000Z",
    "archived_at": null,
    "actual_start_date": null,
    "actual_end_date": null,
    "template_flag": false,
    "project_category": 1,
    "priority": "medium",
    "state": "Active",
    "status": "Yet to start",
    "owner_id": 1000000003,
    "user_ids": [
      1000000004,
      1000000005,
      1000000003
    ]
  }
];

const PEOPLE_MOCK_DATA = [
  {
    "avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427449037762945027/image?variant=SMALL",
    "email": "agent1@gmail.comm",
    "id": 41,
    "name": "agent one"
  },
  {
    "avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427481650884076345/image?variant=SMALL",
    "email": "agent2@gmail.com",
    "id": 42,
    "name": "agent two"
  },
  {
    "avatar_url": "https://fsfrlocal-427412052509114932.int.myfreshworks.dev/api/v2/users/427482566429336387/image?variant=SMALL",
    "email": "agent3@gmail.com",
    "id": 43,
    "name": "agent three"
  }]


const emptyFunction = ()=>{}

module('Integration | Component | module-workloads/people-filter/dropdown-content', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
    this.set('setCurrentView', (view) => {
      this.set('currentActiveView', view);
    })
    this.set('applyFilter', emptyFunction)
    this.set('closeDropdown', emptyFunction)
    this.set('onChange', emptyFunction);
    this.set('setFilterOptions', emptyFunction);
    this.set('updateFilteredList', emptyFunction)
    this.set('onKeyUp', emptyFunction)
    this.set('clear', emptyFunction)
    this.set('selectedChoice',[{id:81},{id:82}]);
  })



  test('it checks group dropdown', async function (assert) {

    this.set('currentActiveView', 'groups-view');
    this.set('setSelectedOptions', emptyFunction);
    this.set('emptyDropdown', emptyFunction);
    await render(hbs`<ModuleWorkloads::PeopleFilter::DropdownContent @onOpen={{this.setSelectedOptions}} @applyFilter={{this.applyFilter}}
    @closeDropdown={{this.closeDropdown}} @setCurrentView={{this.setCurrentView}} @isGroupsView={{true}}
    @selectedChoice={{this.selectedChoice}}
    @currentActiveView={{this.currentActiveView}} @onChange={{this.onChange}} @emptyDropdown={{this.emptyDropdown}} />`);
    assert.ok("Groups filter rendered");
  });

  test('it checks people dropdown', async function (assert) {

    this.set('searchEnabled', true);
    this.set('suggestOptions', []);
    this.set('currentOptions',PEOPLE_MOCK_DATA);
    this.set('currentActiveView', 'people-view');
    this.set('setSelectedOptions', emptyFunction);
    this.set('emptyDropdown', emptyFunction);

    await render(hbs`<ModuleWorkloads::PeopleFilter::DropdownContent @applyFilter={{this.applyFilter}}
    @onOpen={{this.setSelectedOptions}}
    @currentOptions={{this.currentOptions}}
    @setFilterOptions={{this.setFilterOptions}}
    @closeDropdown={{this.closeDropdown}}
    @setCurrentView={{this.setCurrentView}}
    @searchEnabled={{this.searchEnabled}}
    @selectedChoice={{this.selectedChoice}}
    @emptyDropdown={{this.emptyDropdown}}
    @onKeyUp={{this.onKeyUp}}
    @suggestOptions={{this.suggestOptions}}
    @optionsComponent={{component 'module-workloads/people-filter/options/people-option'
    currentActiveView=this.currentActiveView}} @currentActiveView={{this.currentActiveView}} @onChange={{this.onChange}}
    @clear={{this.clear}}
    @options={{this.options}}
    @updateFilteredList={{this.updateFilteredList}} />`);
    await selectSearch('.ember-basic-dropdown-trigger', 'Agent');
    this.set('currentOptions',[]);

    await render(hbs`<ModuleWorkloads::PeopleFilter::DropdownContent @applyFilter={{this.applyFilter}}
    @currentOptions={{this.currentOptions}}
    @closeDropdown={{this.closeDropdown}}
    @setCurrentView={{this.setCurrentView}}
    @selectedChoice={{this.selectedChoice}}
    @emptyDropdown={{this.emptyDropdown}}
    @setFilterOptions={{this.setFilterOptions}}
    @searchEnabled={{this.searchEnabled}}
    @selectedChoice={{this.selectedChoice}}
    @onKeyUp={{this.onKeyUp}}
    @optionsComponent={{component 'module-workloads/people-filter/options/people-option'
    currentActiveView=this.currentActiveView}} @currentActiveView={{this.currentActiveView}} @onChange={{this.onChange}}
    @clear={{this.clear}}
    @suggestOptions={{this.suggestOptions}}
    @options={{this.options}}
    @updateFilteredList={{this.updateFilteredList}} />`);
    await selectSearch('.ember-basic-dropdown-trigger', 'Agent');
    assert.ok("People filter rendered");
  });

  test('it checks projects dropdown', async function (assert) {

    this.set('currentOptions',PROJECT_MOCK_DATA);
    this.set('currentActiveView', 'projects-view');
    this.set('searchEnabled', true);
    this.set('setSelectedOptions', emptyFunction);
    this.set('emptyDropdown', emptyFunction);
    this.set('suggestOptions', []);

    await render(hbs`<ModuleWorkloads::PeopleFilter::DropdownContent @applyFilter={{this.applyFilter}}
      @selectedChoice={{this.selectedChoice}}
      @closeDropdown={{this.closeDropdown}}
      @setCurrentView={{this.setCurrentView}}
      @currentActiveView={{this.currentActiveView}}
      @onKeyUp={{this.onKeyUp}}
      @suggestOptions={{this.suggestOptions}}
      @selectedChoice={{this.selectedChoice}}
      @emptyDropdown={{this.emptyDropdown}}
      @onChange={{this.onChange}}
      @clear={{this.clear}}
      @searchEnabled={{this.searchEnabled}}
      @setFilterOptions={{this.setFilterOptions}}
      @updateFilteredList={{this.updateFilteredList}}
      @currentOptions={{this.currentOptions}} />`);
    await selectSearch('.ember-basic-dropdown-trigger', 'New');
    assert.ok("Projects filter rendered");
  });
});

import Service from '@ember/service';
import ENV from 'freshservice/config/environment';
import StorageObject from 'ember-local-storage/local/object';
import resetStorages from 'ember-local-storage/test-support/reset-storage';
import PeopleFilter from 'freshservice/tests/pages/components/module-workloads/people-filter';

import { resolve } from 'rsvp';
import { set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { selectSearch } from 'ember-power-select/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { render, click, triggerEvent, triggerKeyEvent } from '@ember/test-helpers';
import { ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS } from 'freshservice/constants/workload';


const GROUP_PAYLOAD = [
  {
    "id": 81,
    "name": "Change Team",
    "description": "Change Management Team",
    "escalate_to": null,
    "unassigned_for": "15m",
    "business_hours_id": null,
    "created_at": "2022-03-25T10:22:57Z",
    "updated_at": "2022-03-25T14:51:32Z",
    "auto_ticket_assign": false,
    "restricted": false,
    "approval_required": false,
    "agent_ids": [
      34,
      41,
      42,
      43,
      44,
      45,
      46,
      47,
      48,
      49,
      50,
      51,
      52,
      53,
      54,
      55,
      56,
      57,
      58,
      59,
      60,
      61,
      62,
      63,
      64,
      65,
      66,
      67,
      68,
      69,
      70,
      71,
      72,
      73,
      74,
      75,
      76,
      77,
      78,
      79,
      80,
      81,
      82,
      83,
      84,
      85,
      86,
      87,
      88,
      89,
      90
    ],
    "members": [
      34,
      41,
      42,
      43,
      44,
      45,
      46,
      47,
      48,
      49,
      50,
      51,
      52,
      53,
      54,
      55,
      56,
      57,
      58,
      59,
      60,
      61,
      62,
      63,
      64,
      65,
      66,
      67,
      68,
      69,
      70,
      71,
      72,
      73,
      74,
      75,
      76,
      77,
      78,
      79,
      80,
      81,
      82,
      83,
      84,
      85,
      86,
      87,
      88,
      89,
      90
    ],
    "observers": [],
    "leaders": [],
    "members_pending_approval": [],
    "leaders_pending_approval": [],
    "observers_pending_approval": []
  },
  {
    "id": 78,
    "name": "Major Incident Team",
    "description": "Major Incident Management Team",
    "escalate_to": null,
    "unassigned_for": "15m",
    "business_hours_id": null,
    "created_at": "2022-03-25T10:22:57Z",
    "updated_at": "2022-04-02T17:16:15Z",
    "auto_ticket_assign": false,
    "restricted": false,
    "approval_required": false,
    "agent_ids": [
      34,
      91,
      92
    ],
    "members": [
      34,
      91,
      92
    ],
    "observers": [],
    "leaders": [],
    "members_pending_approval": [],
    "leaders_pending_approval": [],
    "observers_pending_approval": []
  },
  {
    "id": 83,
    "name": "Release Team",
    "description": "Release Team",
    "escalate_to": null,
    "unassigned_for": "15m",
    "business_hours_id": null,
    "created_at": "2022-03-25T10:22:57Z",
    "updated_at": "2022-03-25T14:51:32Z",
    "auto_ticket_assign": false,
    "restricted": false,
    "approval_required": false,
    "agent_ids": [
      34,
      41,
      42,
      43,
      44,
      45,
      46,
      47,
      48,
      49,
      50,
      51,
      52,
      53,
      54,
      55,
      56,
      57,
      58,
      59,
      60,
      61,
      62,
      63,
      64,
      65,
      66,
      67,
      68,
      69,
      70,
      71,
      72,
      73,
      74,
      75,
      76,
      77,
      78,
      79,
      80,
      81,
      82,
      83,
      84,
      85,
      86,
      87,
      88,
      89,
      90
    ],
    "members": [
      34,
      41,
      42,
      43,
      44,
      45,
      46,
      47,
      48,
      49,
      50,
      51,
      52,
      53,
      54,
      55,
      56,
      57,
      58,
      59,
      60,
      61,
      62,
      63,
      64,
      65,
      66,
      67,
      68,
      69,
      70,
      71,
      72,
      73,
      74,
      75,
      76,
      77,
      78,
      79,
      80,
      81,
      82,
      83,
      84,
      85,
      86,
      87,
      88,
      89,
      90
    ],
    "observers": [],
    "leaders": [],
    "members_pending_approval": [],
    "leaders_pending_approval": [],
    "observers_pending_approval": []
  },
  {
    "id": 90,
    "name": "WLM Group",
    "description": "WLM Group",
    "escalate_to": null,
    "unassigned_for": "15m",
    "business_hours_id": null,
    "created_at": "2022-03-25T10:22:57Z",
    "updated_at": "2022-04-02T17:16:15Z",
    "auto_ticket_assign": false,
    "restricted": false,
    "approval_required": false,
    "agent_ids": [
      34,
      91,
      92
    ],
    "members": [
      34,
      91,
      92
    ],
    "observers": [],
    "leaders": [],
    "members_pending_approval": [],
    "leaders_pending_approval": [],
    "observers_pending_approval": []
  },
  {
    "id": 91,
    "name": "WLM Test",
    "description": "WLM Test",
    "escalate_to": null,
    "unassigned_for": "15m",
    "business_hours_id": null,
    "created_at": "2022-03-25T10:22:57Z",
    "updated_at": "2022-04-02T17:16:15Z",
    "auto_ticket_assign": false,
    "restricted": false,
    "approval_required": false,
    "agent_ids": [
      34,
      91,
      92
    ],
    "members": [
      34,
      91,
      92
    ],
    "observers": [],
    "leaders": [],
    "members_pending_approval": [],
    "leaders_pending_approval": [],
    "observers_pending_approval": []
  }
]

const USER_PAYLOAD = [
  {
    "avatar_url": "",
    "email": "agent52@gmail.com",
    "id": 91,
    "name": "1agent fiftytwo"
  },
  {
    "avatar_url": "",
    "email": "agent53@gmail.com",
    "id": 92,
    "name": "agent fiftythree"
  },
  {
    "email": "chris.blesson@freshworks.com",
    "id": 34,
    "name": "Blesson"
  },
   {
    "avatar_url": "https://freshworks173.freshworks.com/api/v2/users/152806053332157138/image?variant=SMALL",
    "email": "chris.blesson@freshworks.com",
    "id": 41,
    "name": "1Blesson"
  },
  {
    "avatar_url": "https://freshworks173.freshworks.com/api/v2/users/152806053332157138/image?variant=SMALL",
    "email": "chris.blesson@freshworks.com",
    "id": 42,
    "name": "user one"
  }
]
const USER_PAYLOAD_SINGLE_USER = {
  users:[
   {
    "avatar_url": "https://freshworks173.freshworks.com/api/v2/users/152806053332157138/image?variant=SMALL",
    "email": "chris.blesson@freshworks.com",
    "id": 41,
    "name": "1Blesson"
  }],
  "meta": {
    "total_pages": 2,
    "total": 53,
    "page": 2
  }
}
const PROJECT_PAYLOAD = [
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
  },
  {
    "id": 2,
    "name": "Test project 1",
  },
  {
    "id": 3,
    "name": "Test project 2",
  },
  {
    "id": 4,
    "name": "Test project 3",
  },
  {
    "id": 5,
    "name": "Test project 4",
  }
]
const USER_STATE = {
  "users": USER_PAYLOAD,
  "groups": GROUP_PAYLOAD,
  "body": {
    "projects": PROJECT_PAYLOAD
  },
  "meta": {
    "total_pages": 2,
    "total": 53,
    "page": 2
  }
}
const MOCK_RESPONSE = {
  json: () => USER_STATE,
  ...USER_STATE
}
const EMPTY_MOCK_RESPONSE = {
  json: () => USER_PAYLOAD_SINGLE_USER,
  ...USER_PAYLOAD_SINGLE_USER
}

const FALLBACK_STATE = {
  "users": [],
  "groups": [],
  "body": {
    "projects": []
  },
  "meta": {
    "total_pages": 1,
    "total": 1,
    "page": 1
  }
}

const FALLBACK_MOCK_RESPONSE = {
  ...FALLBACK_STATE,
  json:()=>{return {...FALLBACK_STATE}}
}

const MOCK_FETCH_SERVICE = Service.extend({

  request(path, options) {
    let response = null;
    this.setProperties({
      path,
      options
    });
    if (path === '/itil/members/suggest?q=Agent') {
      response = MOCK_RESPONSE;
    }
    else if (path === '/itil/members/suggest?q=') {
      response = MOCK_RESPONSE;
    }
     else if (path === '/itil/members?page=1&per_page=30' || path === '/itil/members?page=1&per_page=30&ids=91,92,34,41,42' || path === '/itil/members?page=1&per_page=30&ids=91') {
      response = MOCK_RESPONSE;
    } else if (path === '/itil/members?page=1&per_page=50' || path ==='/itil/members?page=1&per_page=30&ids=42,41,34,92,91') {
      response = MOCK_RESPONSE;
    }
    else if (path === '/itil/members?ids=41,42&per_page=30') {
      response = MOCK_RESPONSE;
    }
    else if (path === '/itil/members?ids=41&per_page=30') {
      response = EMPTY_MOCK_RESPONSE;
    }
    else if (path === 'freshrelease/settings/suggest-my-projects?placeholder[query]=New') {
      response = MOCK_RESPONSE;
    }
    else if (path === 'freshrelease/settings/suggest-my-projects?placeholder[query]=' || path === '/itil/members/filter-by-projects?page=1&per_page=30&ids=1,2,3,4,5') {
      response = MOCK_RESPONSE;
    }
    else if (path === '/itil/members/filter-by-projects?ids=1&page=1&per_page=30' || path === '/itil/members/filter-by-projects?page=1&per_page=30') {
      response = MOCK_RESPONSE;
    }
    else if (path === 'groups?filter=my_agent_groups' || path === 'freshrelease/settings/filter_projects?query_params[query_hash][0][condition]=id&query_params[query_hash][0][operator]=is_in&query_params[query_hash][0][value]=5,4,3,2,1&placeholder[query]=') {
      response = MOCK_RESPONSE;
    }
    else if (path === 'freshrelease/settings/filter_projects?query_params[query_hash][0][condition]=id&query_params[query_hash][0][operator]=is_in&query_params[query_hash][0][value]=1&placeholder[query]=' || path === 'freshrelease/settings/filter_projects?query_params[query_hash][0][condition]=id&query_params[query_hash][0][operator]=is_in&query_params[query_hash][0][value]=1,2,3,4,5&placeholder[query]=') {
      response = MOCK_RESPONSE;
    }
    else if (path === 'freshrelease/settings/filter_projects?query_params[query_hash][0][condition]=id&query_params[query_hash][0][operator]=is_in&query_params[query_hash][0][value]=1&query_params[query_hash][1][condition]=project_configuration.status_id&query_params[query_hash][1][operator]=is_in&query_params[query_hash][1][value]=1,2&placeholder[query]=') {
      response = MOCK_RESPONSE;
    }
    else if (path === '/itil/members/filter_by_groups?ids=81,78&page=1&per_page=30') {
      response = MOCK_RESPONSE;
    }
    else if (path === '/itil/members/filter_by_groups?ids=81,78&page=1&per_page=50') {
      response = MOCK_RESPONSE;
    }
    else if (path === 'freshrelease/settings/filter_projects?query_params[id]=1&placeholder[query]=') {
      response = MOCK_RESPONSE;
    }
    else if (path === 'workload/allocations?period=2022-04-24,2022-04-27&user_ids=41&entity_type=problem,change,ticket,release,task,issue') {
      response = {
        "user_allocations": []
      };
    }
    else if (path === 'workload/allocations?period=2022-04-24,2022-04-12&user_ids=91&entity_type=problem,change,ticket,release,task,issue') {
      response = {
        "user_allocations": [{
            "user_id": 41,
            "allocations": [
                {
                    "allocation_minutes": 0,
                    "item_count": 1,
                    "allocation_percentage": 0,
                    "allocation_status": null,
                    "date": "2022-04-06"
                }
            ]
        }]
      };
    }
    else {
      response = FALLBACK_MOCK_RESPONSE;
    }
    return resolve(response);
  },
  json() {
    return [];
  },
  host: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/` : '/api/_/'
})

const OWN_WORKLOAD_USER = {
	privileges: ['manage_tickets', 'view_problems', 'view_changes', 'view_releases', 'view_projects'],
	hasActiveFreshId: true,
	isAssumedUser: false
};

const GROUP_MEMBERS_WORKLOAD_USER = {
	privileges: ['manage_group_members_workload'],
	hasActiveFreshId: true,
	isAssumedUser: false,
  userId: 34
};

const IS_ASSUMED_USER = {
	privileges: ['manage_group_members_workload', 'manage_project_members_workload'],
	isAssumedUser: true
}

const PROJECT_MEMBER_WORKLOAD_USER = {
	privileges: ['manage_project_members_workload'],
	hasActiveFreshId: true,
	isAssumedUser: false,
  userId: 34
};

const emptyFunction = ()=>{};
const getChoiceIndex = (choiceList, choiceText) => {
  let nextChoice;
  choiceList.forEach((list, index) => {
    if (list.innerText === choiceText) {
      nextChoice =  index;
    }
  })
  return nextChoice;
};

const getChoiceOrder = (choiceList) => {
  let options = [];
  choiceList.forEach(choice => {
    options.push(choice.innerText);
  })
  return options;
}

module('Integration | Component | module-workloads/people-filter', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  hooks.beforeEach(function(){
		stubCurrentUser(GROUP_MEMBERS_WORKLOAD_USER);
    this.router = this.owner.lookup('router:main');
    this.model = { ... ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS, entity_filters:'problem,change,ticket,release,task,project_task' } ;
    this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
    this.set('agentGroups',[{id:'81',name:'Change Team'},{id:'78',name:'Asset Team'},{id:'79',name:'Capacity Management team'},{id:'80',name:'Database team'},{id:'81',name:'Delivery team'}]);
    this.set('selectedList',[{id:'1',name:'Agent One'},{id:'2',name:'Agent Two'}]);
    this.set('filteredList',[{id:'1',name:'Agent One'},{id:'2',name:'Agent Two'},{id:'3',name:'Agent Three'}]);
    this.set('selectedProjectsById',[{id:'1',name:'New Project'}]);
    this.set('filteredProjectList',[{id:'1',name:'New Project'},{id:'2',name:'New Project 1'}]);
    this.set('resetFilter',emptyFunction);
    this.set('updateSelectedGroupUsers',emptyFunction);
    this.set('updateSelectedProjectUsers', emptyFunction);
    this.set('setUsers', emptyFunction);
    this.set('updateCurrentFilter', emptyFunction);
    this.set('resetCurrentPage', emptyFunction);
    this.set('updateSelectedProjects', emptyFunction);
    this.set('updateSelectedGroups', emptyFunction);
    this.set('updateHasPagination', emptyFunction);
    this.set('onPageChange', emptyFunction);
    let mockStorage = StorageObject.extend();
		mockStorage.reopenClass({
			initialState() {
				return {
          effortView: null,
          entityFilters: null,
          optOutAgentTimezone: [],
          recentFilters: {}
				};
			},
		});
		this.owner.register("storage:workload", mockStorage);
  })

  hooks.afterEach(function () {
		window.localStorage.removeItem('storage:workload');
		resetStorages();
	});

  hooks.after(function () {
		this.owner.destroy("service:current-user");
    this.owner.destroy("service:fetch");
	});

  async function renderComponent() {
		await render(hbs`<div id="wlm-module-container">
                    <div data-wlm-filter-test="wlm-filter-test"></div>
                    <div id="people-header">
                     <div id="wlm-filter-wormhole" data-wlm-filter="wlm-filter">
                      <ModuleWorkloads::PeopleFilter
                        @model={{this.model}}
                        @agentGroups={{this.agentGroups}}
                        @resetFilter={{this.resetFilter}}
                        @resetCurrentPage={{this.resetCurrentPage}}
                        @setUsers={{this.setUsers}}
                        @updateSelectedProjectUsers={{this.updateSelectedProjectUsers}}
                        @updateSelectedUsers={{this.updateSelectedUsers}}
                        @updateCurrentFilter={{this.updateCurrentFilter}}
                        @updateSelectedGroups={{this.updateSelectedGroups}}
                        @updateHasPagination={{this.updateHasPagination}}
                        @onPageChange={{this.onPageChange}}
                       >
                      </ModuleWorkloads::PeopleFilter>
                     </div>
                     <div data-wlm-filter-reset="wlm-filter-reset"></div>
                    </div>
                   </div>`);
	}
  test('it checks groups clear filter flow', async function(assert) {
    set(this,'model.filter','groups-view');
    set(this,'model.group_ids','81');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.clearButton();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    assert.ok(PeopleFilter.peopleFilterDropdownPresence, 'Group dropdown rendered');
  });

  test('it checks groups apply filter flow', async function(assert) {
    set(this,'model.filter','groups-view');
    set(this,'model.group_ids','81');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    assert.equal(PeopleFilter.peopleFilterSelectedChoices.length, 2, 'Selected choices are applied');
  });

   test('it checks reset filter flow', async function(assert) {
    set(this,'model.filter','groups-view');
    set(this,'model.group_ids','81,78');
    await renderComponent();
    await PeopleFilter.resetDropdownTrigger();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.groupRadioBtn();
    await PeopleFilter.applyButton();
     await PeopleFilter.peopleFilterTrigger();
    assert.equal(PeopleFilter.peopleFilterSelectedChoices.length, 0, 'Selected choices are applied');
  });

  test('it checks project clear filter flow', async function(assert) {
    set(this,'model.filter','projects-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.clearButton();
    assert.equal(PeopleFilter.peopleFilterSelectedChoices.length, 0, 'Selected choices are cleared');
  });

  test('it checks project apply filter flow', async function(assert) {
    set(this,'model.filter','projects-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    assert.ok(PeopleFilter.peopleFilterDropdownPresence, 'Selected choice is applied');
  });

  test('it checks people clear filter flow', async function(assert) {
    set(this,'model.filter','people-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.removeChoice();
    await PeopleFilter.clearButton();
    assert.equal(PeopleFilter.peopleFilterSelectedChoices.length, 0, 'Selected choices are cleared');
  });

  test('it checks people apply filter flow', async function(assert) {
    set(this,'model.filter','people-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    let choiceKeyUp = this.element.querySelector('[data-option-index="2"]');
    triggerKeyEvent(choiceKeyUp, 'keyup', 'Enter');
    assert.ok(PeopleFilter.peopleFilterOptionPresence, 'Selected choices are applied');
  });

  test('it checks people with user Id flow', async function(assert) {
    set(this,'model.filter','people-view');
    set(this,'model.user_ids','41');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.clearButton();
    assert.equal(PeopleFilter.peopleFilterSelectedChoices.length, 0, 'Selected choices are cleared');

  });

   test('it checks projects with project Id flow', async function(assert) {
    set(this,'model.filter','projects-view');
    set(this,'model.project_ids','1');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.clearButton();
    assert.equal(PeopleFilter.peopleFilterSelectedChoices.length, 0, 'Selected choices are cleared');
  });

   test('it checks select people options', async function(assert) {
    set(this,'model.filter','people-view');
    set(this,'model.user_ids','41');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    let choiceKeyUp = this.element.querySelector('[data-option-index="0"]');
    await click(choiceKeyUp);
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    assert.ok(PeopleFilter.peopleFilterOptionPresence, 'First user selected and applied');
  });

  test('it checks enter key press project options', async function(assert) {
    set(this,'model.filter','projects-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    let choiceKeyUp = this.element.querySelector('[data-option-index="0"]');
    triggerKeyEvent(choiceKeyUp, 'keyup', 'Enter');
    assert.ok(PeopleFilter.peopleFilterChoicesPresenceCollection.length, 'Enter key press flow validated');
  });

  test('it checks for queryFallbacks', async function(assert) {
    set(this,'model.filter','projects-v');
    await renderComponent();
    set(this,'model.filter','groups-view');
   await renderComponent();
    set(this,'model.filter','people-view');
    set(this,'model.user_ids','100');
    await renderComponent();
    set(this,'model.filter','projects-view');
    set(this,'model.project_ids','100');
    await renderComponent();
    set(this,'model.filter','groups-view');
    set(this,'model.group_ids','200');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    assert.notOk(PeopleFilter.peopleFilterOptionPresence, 'Option should not be available');
  });

  test('it checks with group privilege', async function(assert) {
    stubCurrentUser(GROUP_MEMBERS_WORKLOAD_USER);
    set(this,'model.filter','groups-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    assert.notOk(PeopleFilter.peopleFilterProjectsView, 'Projects view should not be shown');
    set(this,'model.filter','people-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    assert.ok(PeopleFilter.peopleFilterPeopleView, 'People view should be shown');
  });

  test('it checks without group privilege', async function(assert) {
    stubCurrentUser(PROJECT_MEMBER_WORKLOAD_USER);
    set(this,'model.filter','groups-view');
    await renderComponent();
    assert.ok('Flow reached query fallback')
    await PeopleFilter.peopleFilterTrigger();
    assert.notOk(PeopleFilter.peopleFilterGroupView, 'Group view shouldnt be shown');
  });

  test('it checks with project privilege', async function(assert) {
    stubCurrentUser(PROJECT_MEMBER_WORKLOAD_USER);
    set(this,'model.filter','projects-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    assert.ok(PeopleFilter.peopleFilterProjectsView, 'People view should be shown');
    set(this,'model.filter','people-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    assert.ok(PeopleFilter.peopleFilterPeopleView, 'People view should be shown');
  });

  test('it checks without project privilege', async function(assert) {
    stubCurrentUser(GROUP_MEMBERS_WORKLOAD_USER);
    set(this,'model.filter','projects-view');
    await renderComponent();
    assert.ok('Flow reached query fallback')
    await PeopleFilter.peopleFilterTrigger();
    let projectButton = this.element.querySelector('#wlm-people-filter-projects-view');
    assert.dom(projectButton).doesNotExist();
  });

  test('it checks without project and group privilege', async function(assert) {
    stubCurrentUser(OWN_WORKLOAD_USER);
    set(this,'model.filter','people-view');
    await renderComponent();
    assert.dom('[data-test-id="wlm-capacity-people-filter-dd-trigger"]').doesNotExist();
  });

	test('it checks assumed user flow', async function(assert) {
    stubCurrentUser(IS_ASSUMED_USER);
    set(this,'model.filter','people-view');
    await renderComponent();
		await click('[data-test-id="wlm-capacity-people-filter-dd-trigger"]');
		let projectButton = this.element.querySelector('#wlm-people-filter-projects-view');
    assert.dom(projectButton).doesNotExist();
  });
  test('it handles page change', async function(assert) {
    set(this, 'model.filter', 'groups-view');
    set(this, 'model.group_ids', '81,78,79');
    await renderComponent();
    await PeopleFilter.nextPage();
    assert.ok('Next page triggered');
  });

  // Groups flow - auto suggest
  test('Select all the group from the dropdown validate There are no agent groups to show', async function (assert) {
    set(this, 'model.filter', 'groups-view');
    set(this, 'model.group_ids', '81,78,79');
    await renderComponent();
    await PeopleFilter.resetDropdownTrigger();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.groupRadioBtn();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.dropdownTrigger();
    let noMessageText = this.element.querySelector('.ember-power-select-option--no-matches-message');
    assert.equal(noMessageText.innerText, this.intl.t('fs.workload.people_filter.empty_groups_filter'));
  });

  test('Select the group from the dropdown and make sure select items are removed from the list', async function (assert) {
    set(this, 'model.filter', 'groups-view');
    set(this, 'model.group_ids', '81');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.groupRadioBtn();
    await PeopleFilter.dropdownTrigger();
    let dropdownChoices = []
    this.element.querySelectorAll('.ember-power-select-option').forEach(item => { dropdownChoices.push(item.innerText) });
    let selectedChoiceExist = dropdownChoices.includes('Change Team');
    assert.equal(selectedChoiceExist, false, 'Selected choice not listed in the list of choices');
  });

  test('Select the group from the dropdown and remove it by clicking X and make sure removed items are listed in dropdown', async function (assert) {
    set(this, 'model.filter', 'groups-view');
    set(this, 'model.group_ids', '81');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.groupRadioBtn();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.removeChoice();
    await PeopleFilter.dropdownTrigger();
    let currentOptions = PeopleFilter.dropdownOptions.map(item => item.text);
    assert.equal(currentOptions.includes('Change Team'), true, 'Selected choice listed in the list of choices');
  });

  test('Select few groups ex: A, B, and C apply and clear it. come back again and select D, B and E group, apply and clear it', async function (assert) {
    // Change Team -> A
    // Major Incident team -> B
    // Release Team -> C
    // WLM Group -> D
    // WLM Test -> E
    set(this, 'model.filter', 'groups-view');
    set(this, 'model.group_ids', '81,78,83');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.clearButton();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    let choicesList = this.element.querySelectorAll('.ember-power-select-option');
    let nextOption = getChoiceIndex(choicesList, 'WLM Group');
    await click(`[data-option-index="${nextOption}"]`);
    await PeopleFilter.dropdownTrigger();
    choicesList = this.element.querySelectorAll('.ember-power-select-option');
    nextOption = getChoiceIndex(choicesList, 'Major Incident Team');
    await click(`[data-option-index="${nextOption}"]`);
    await PeopleFilter.dropdownTrigger();
    choicesList = this.element.querySelectorAll('.ember-power-select-option');
    nextOption = getChoiceIndex(choicesList, 'WLM Test');
    await click(`[data-option-index="${nextOption}"]`);
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.clearButton();
    await PeopleFilter.dropdownTrigger();
    choicesList = this.element.querySelectorAll('.ember-power-select-option');
    let orderedChoices = getChoiceOrder(choicesList);
    assert.deepEqual(orderedChoices, ['WLM Test', 'Major Incident Team', 'WLM Group', 'Release Team', 'Change Team'])
  })

  test('Check whether selected options are persisted at browser level', async function (assert) {
    stubCurrentUser(GROUP_MEMBERS_WORKLOAD_USER);
    set(this, 'model.filter', 'groups-view');
    set(this, 'model.group_ids', '81,78,83');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.applyButton();
    let workloadStore = JSON.parse(localStorage.getItem('storage:workload'));
    assert.equal(workloadStore.recentFilters['34']['groups-view'], '83,78,81,90,91', 'Local store updated');
  })

  // People - auto suggest
  test('Select all the people from the dropdown validate There are no people to show', async function(assert) {
    set(this,'model.filter','people-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    for(let i = 1; i <= 5; i++) {
      await PeopleFilter.dropdownTrigger();
      await PeopleFilter.firstOption();
    }
    await PeopleFilter.dropdownTrigger();
    assert.equal(PeopleFilter.suggestNoMessage, this.intl.t('fs.workload.people_filter.empty_people_filter'));
  });

  test('Select people from the dropdown and make sure select items are removed from the list', async function (assert) {
    set(this,'model.filter','people-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.dropdownTrigger();
    let currentOptions = PeopleFilter.dropdownUserOptions.map(item => item.text);
    assert.equal(currentOptions.includes('1agent fiftytwo'), false, 'Options removed from list');
  });

  test('Select the people from the dropdown and remove it by clicking X and make sure removed items are listed in dropdown', async function (assert) {
    set(this,'model.filter','people-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.removeChoice();
    await PeopleFilter.dropdownTrigger();
    let currentOptions = PeopleFilter.dropdownUserOptions.map(item => item.text);
    assert.equal(currentOptions.includes('1agent fiftytwo'), true, 'Options removed from selected choices are listed');
  });

  test('Select few users ex: A, B, and C apply and clear it. come back again and select D, B and E user, apply and clear it', async function (assert) {
    // 1agent fiftytwo -> A
    // agent fiftythree -> B
    // Blesson -> C
    // 1Blesson -> D
    // user one -> E
    set(this,'model.filter','people-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.clearButton();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.fourthOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.secondOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.thirdOption();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.clearButton();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    let orderedChoices = PeopleFilter.dropdownUserOptions.map(item => item.text);
    assert.deepEqual(orderedChoices, ['user one', 'agent fiftythree', '1Blesson', 'Blesson', '1agent fiftytwo'], 'Selected choices are in the order E, B, D, C and A');
  })

  test('Check whether selected user options are persisted at browser level', async function (assert) {
    stubCurrentUser(GROUP_MEMBERS_WORKLOAD_USER);
    set(this,'model.filter','people-view');
    set(this,'model.user_ids','91');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.applyButton();
    let workloadStore = JSON.parse(localStorage.getItem('storage:workload'));
    assert.equal(workloadStore.recentFilters['34']['people-view'], '42,41,34,92,91', 'Local store updated');
  })

  // Project - auto suggest
  test('Select all the projects from the dropdown validate There are no people to show', async function(assert) {
    set(this,'model.filter','projects-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    for(let i = 1; i <= 5; i++) {
      await PeopleFilter.dropdownTrigger();
      await PeopleFilter.firstOption();
    }
    await PeopleFilter.dropdownTrigger();
    assert.equal(PeopleFilter.suggestNoMessage, this.intl.t('fs.workload.people_filter.empty_project_filter'));
  });

  test('Select project from the dropdown and make sure select items are removed from the list', async function (assert) {
    set(this,'model.filter','projects-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.dropdownTrigger();
    let currentOptions = PeopleFilter.dropdownUserOptions.map(item => item.text);
    assert.equal(currentOptions.includes('New application rollout (sample project)'), false, 'Options removed from list');
  });

  test('Select few projects ex: A, B, and C apply and clear it. come back again and select D, B and E project, apply and clear it', async function (assert) {
    // New application rollout (sample project) -> A
    // Test project 1 -> B
    // Test project 2 -> C
    // Test project 3 -> D
    // Test project 4 -> E
    set(this,'model.filter','projects-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.firstOption();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.clearButton();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.fourthOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.secondOption();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.thirdOption();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.clearButton();
    await PeopleFilter.applyButton();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    let orderedChoices = PeopleFilter.dropdownUserOptions.map(item => item.text);
    assert.deepEqual(orderedChoices, ['Test project 4', 'Test project 1', 'Test project 3', 'Test project 2', 'New application rollout (sample project)'], 'Selected choices are in the order E, B, D, C and A')
  })

  test('Check whether selected project options are persisted at browser level', async function (assert) {
    stubCurrentUser(PROJECT_MEMBER_WORKLOAD_USER);
    set(this,'model.filter','projects-view');
    set(this,'model.project_ids','1');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.dropdownTrigger();
    await PeopleFilter.applyButton();
    let workloadStore = JSON.parse(localStorage.getItem('storage:workload'));
    assert.equal(workloadStore.recentFilters['34']['projects-view'], '5,4,3,2,1', 'Local store updated');
  })

  // dropdown content search
  test('Trigger dropdown search', async function (assert) {
    set(this, 'model.filter', 'groups-view');
    set(this, 'model.group_ids', '81,78,79');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.groupRadioBtn();
    await selectSearch('.search-container .ember-basic-dropdown-trigger', 'WLM');
    let currentOptions = PeopleFilter.dropdownOptions.map(item => item.text.includes('WLM'));
    await triggerEvent('.ember-power-select-trigger-multiple-input', 'keydown', {
      metaKey: true,
      which: 65
    });
    assert.ok(currentOptions.every(choice => choice === true), 'WLM text options are shown');
  });

  test('Select dropdown search text with ctrl key', async function (assert) {
    set(this, 'model.filter', 'people-view');
    await renderComponent();
    await PeopleFilter.peopleFilterTrigger();
    await PeopleFilter.groupRadioBtn();
    await selectSearch('.search-container .ember-basic-dropdown-trigger', 'WLM');
    let currentOptions = PeopleFilter.dropdownOptions.map(item => item.text.includes('WLM'));
    await triggerEvent('.ember-power-select-trigger-multiple-input', 'keydown', {
      ctrlKey: true,
      which: 65
    });
    assert.ok(currentOptions.every(choice => choice === true), 'WLM text options are shown');
  });
});

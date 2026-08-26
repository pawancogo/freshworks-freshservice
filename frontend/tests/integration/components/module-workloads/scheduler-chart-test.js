import moment from 'moment';
import Service from '@ember/service';
import ENV from 'freshservice/config/environment';
import Workload from 'freshservice/tests/pages/components/module-workloads/workload';
import PeopleFilter from 'freshservice/tests/pages/components/module-workloads/people-filter';

import { resolve } from 'rsvp';
import { set } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { module, skip, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { task, timeout } from 'ember-concurrency';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, click, triggerEvent, waitFor } from '@ember/test-helpers';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS } from 'freshservice/constants/workload';
import { setLocaleAndTimeZoneForMoment } from "freshservice/tests/lib/set-locale-timezone-moment"

class MockService1 extends Service {

  ticketFormFieldHash = Object.freeze({
    status: {
      choices: [
        { id: 1, value: 'Low' },
        { id: 2, value: 'Medium' },
        { id: 3, value: 'High' }
      ]
    }
  });
  @task(function* () {
    yield timeout(50);
  }).restartable() fetchModuleFields;

  getFormField = () => {
    return {
      choices: [
        { id: 1, value: 'Open' },
        { id: 2, value: 'Pending' },
        { id: 3, value: 'Resolved' }
      ]
    }
  }
	setModuleFormFieldsMeta(moduleName, meta) {
		this[`${moduleName}FormFieldsMeta`] = meta || {};
	}
}

const BUSINESS_CALENDAR_DATA = {
	"business_time_data": {
		"working_hours": {
			"1": {
				"beginning_of_workday": "8:00 am",
				"end_of_workday": "5:00 pm"
			},
			"2": {
				"beginning_of_workday": "8:00 am",
				"end_of_workday": "5:00 pm"
			},
			"3": {
				"beginning_of_workday": "8:00 am",
				"end_of_workday": "5:00 pm"
			},
			"4": {
				"beginning_of_workday": "8:00 am",
				"end_of_workday": "5:00 pm"
			},
			"5": {
				"beginning_of_workday": "8:00 am",
				"end_of_workday": "5:00 pm"
			}
		},
		"weekdays": [
			1,
			2,
			3,
			4,
			5
		],
		"fullweek": false
	},
	"holiday_data": [
		[
			"Jan 16",
			"Birthday of Martin Luther King Jr"
		],
		[
			"Feb 20",
			"Washington’s Birthday"
		],
		[
			"May 28",
			"Memorial Day"
		],
		[
			"Jul 04",
			"Independence Day"
		],
		[
			"Sep 03",
			"Labor Day"
		],
		[
			"Oct 08",
			"Columbus Day"
		],
		[
			"Nov 11",
			"Veterans Day"
		],
		[
			"Nov 22",
			"Thanksgiving Day"
		],
		[
			"Dec 25",
			"Christmas Day"
		],
		[
			"Jan 01",
			"New Year’s Day"
		]
	],
	"is_default": true,
	"name": "Default",
	"time_zone": "Chennai",
	"workspace_id": 2
};

const holiday_dates = BUSINESS_CALENDAR_DATA.holiday_data.map(holiday => holiday[0]);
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
  }
]

const USER_PAYLOAD = [
  {
    "avatar_url": "",
    "email": "agent52@gmail.com",
    "id": 91,
    "name": "1agent fiftytwo",
		"time_zone":"Chennai"
  },
  {
    "avatar_url": "",
    "email": "agent53@gmail.com",
    "id": 92,
    "name": "agent fiftythree",
		"time_zone":"Chennai"
  },
  {
    "email": "chris.blesson@freshworks.com",
    "id": 34,
    "name": "Blesson",
		"time_zone":"Chennai",
    "business_calendar": BUSINESS_CALENDAR_DATA
  },
  {
    "avatar_url": "https://freshworks173.freshworks.com/api/v2/users/152806053332157138/image?variant=SMALL",
    "email": "chris.blesson@freshworks.com",
    "id": 41,
    "name": "1Blesson",
    "time_zone":"Chennai",
    "business_calendar": BUSINESS_CALENDAR_DATA
  }
]
const USER_PAYLOAD_SINGLE_USER = {
  users: [
    {
      "avatar_url": "https://freshworks173.freshworks.com/api/v2/users/152806053332157138/image?variant=SMALL",
      "email": "chris.blesson@freshworks.com",
      "id": 41,
      "name": "1Blesson",
      "time_zone":"Chennai",
      "business_calendar": BUSINESS_CALENDAR_DATA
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
  }
]

const GANTT_PAYLOAD = [
  {
    "id": 23,
    "human_display_id": "PRB-6",
    "subject": "Change test",
    "status": 1,
    "priority": 1,
    "status_category": "delayed",
    "planned_start_date": "2022-05-02T00:15:00+05:30",
    "planned_end_date": "2022-05-11T00:30:00+05:30",
    "change_type": 1,
    "agent_id": 41,
    "is_editable": true
  },
  {
    "id": 24,
    "human_display_id": "PRB-7",
    "subject": "Gannt",
    "status": 1,
    "priority": 1,
    "status_category": "open",
    "planned_start_date": "2022-04-06T00:30:00+05:30",
    "planned_end_date": "2022-05-24T00:15:00+05:30",
    "change_type": 1,
    "agent_id": 41,
    "is_editable": true
  },
  {
    "id": 25,
    "human_display_id": "PRB-8",
    "subject": "Test for Gannt",
    "status": 2,
    "priority": 1,
    "status_category": "in-progress",
    "planned_start_date": "2022-05-09T00:30:00+05:30",
    "planned_end_date": "2022-05-31T00:00:00+05:30",
    "change_type": 1,
    "agent_id": 41,
    "is_editable": true
  },
  {
    "id": 26,
    "human_display_id": "PRB-9",
    "subject": "Test for Done Gannt",
    "status": 2,
    "priority": 1,
    "status_category": "delayed",
    "planned_start_date": "2022-05-09T00:00:00+05:30",
    "planned_end_date": "2022-05-13T00:30:00+05:30",
    "change_type": 1,
    "agent_id": 41,
    "is_editable": true
  },
  {
    "id": 27,
    "human_display_id": "PRB-10",
    "subject": "Test for Done Gannt - 2",
    "status": 2,
    "priority": 1,
    "status_category": "delayed",
    "planned_start_date": "2022-05-09T00:00:00+05:30",
    "planned_end_date": "2022-05-13T01:00:00+05:30",
    "change_type": 1,
    "agent_id": 41,
    "is_editable": true
  },
  {
    "id": 28,
    "human_display_id": "PRB-11",
    "subject": "Test for Done Gannt - 3",
    "status": 3,
    "priority": 1,
    "status_category": "delayed",
    "planned_start_date": "2022-05-09T01:00:00+05:30",
    "planned_end_date": "2022-05-13T00:15:00+05:30",
    "change_type": 1,
    "agent_id": 41,
    "is_editable": true
  },
	{
    "id": 30,
    "human_display_id": "PRB-8",
    "subject": "Test for Gannt",
    "status": 2,
    "priority": 1,
    "status_category": "in-progress",
    "planned_start_date": "2022-05-31T00:30:00+05:30",
    "planned_end_date": "2022-06-03T00:00:00+05:30",
    "change_type": 1,
    "agent_id": 91,
    "is_editable": true
  },
]

const ALLOCATION_PAYLOAD = [{"user_id":41,"allocations":[{"allocation_minutes":700,"item_count":1,"percentage":129,"allocation_status":1,"date":"2022-05-01","available_hours": 26,
"available_percentage": 4},{"allocation_minutes":600,"item_count":1,"percentage":111,"allocation_status":1,"date":"2022-05-02","available_hours": 26,
"available_percentage": 4},{"allocation_minutes":100,"item_count":1,"percentage":18,"allocation_status":3,"date":"2022-05-03","available_hours": 26,
"available_percentage": 4},{"allocation_minutes":520,"item_count":1,"percentage":96,"allocation_status":3,"date":"2022-05-04","available_hours": 26,
"available_percentage": 4},{"allocation_minutes":540,"item_count":1,"percentage":100,"allocation_status":2,"date":"2022-05-05","available_hours": 26,
"available_percentage": 4},{"allocation_minutes":545,"item_count":1,"percentage":100,"allocation_status":null,"date":"2022-05-06","available_hours": 26,
"available_percentage": 4}]},{"user_id":1,"allocations":[{"allocation_minutes":700,"item_count":1,"percentage":129,"allocation_status":1,"date":"2022-05-01","available_hours": 26,
"available_percentage": 4},{"allocation_minutes":600,"item_count":1,"percentage":111,"allocation_status":1,"date":"2022-05-02","available_hours": 26,
"available_percentage": 4},{"allocation_minutes":100,"item_count":1,"percentage":18,"allocation_status":3,"date":"2022-05-03","available_hours": 26,
"available_percentage": 4},{"allocation_minutes":520,"item_count":1,"percentage":96,"allocation_status":3,"date":"2022-05-04","available_hours": 26,
"available_percentage": 4},{"allocation_minutes":540,"item_count":1,"percentage":100,"allocation_status":2,"date":"2022-05-05","available_hours": 26,
"available_percentage": 4},{"allocation_minutes":545,"item_count":1,"percentage":100,"allocation_status":null,"date":"2022-05-06","available_hours": 26,
"available_percentage": 4}]}]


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
    else if (path === '/itil/members?page=1&per_page=30') {
      response = MOCK_RESPONSE;
    } else if (path === '/itil/members?page=1&per_page=50') {
      response = MOCK_RESPONSE;
    } else if (path === 'workload/settings') {
			response = {
				'workload_settings': {
					'allocation_levels': {
						'low_workload': {
							'inclusive': false,
							"percentage": 80
						},
						'high_workload': {
							'inclusive': true,
							'percentage': 100
						}
					}
				}
			}
		}
    else if (path === '/itil/members?page=1&per_page=30&ids=41,42') {
      response = MOCK_RESPONSE;
    }
    else if (path === '/itil/members?page=1&per_page=30&ids=41') {
      response = EMPTY_MOCK_RESPONSE;
    }
    else if (path === '/freshrelease/settings/suggest_my_projects?placeholder[query]=New') {
      response = MOCK_RESPONSE;
    }
    else if (path === '/itil/members/filter-by-projects?page=1&per_page=30&ids=1') {
      response = MOCK_RESPONSE;
    }
    else if (path === 'groups?filter=my_agent_groups') {
      response = MOCK_RESPONSE;
    }
    else if (path === '/itil/members/filter-by-groups?page=1&per_page=30&ids=81,78') {
      response = MOCK_RESPONSE;
    }
    else if (path === '/itil/members/filter-by-groups?page=1&per_page=50&ids=81,78') {
      response = MOCK_RESPONSE;
    }
    else if (path === 'freshrelease/settings/filter_projects?query_params[id]=1&placeholder[query]=') {
      response = MOCK_RESPONSE;
    }
    else if (path === 'workload/allocations?period=2022-04-24,2022-04-27&user_ids=91,92,34,41&entity_type=problem,change,ticket,release,task,issue') {
      response = {
        "user_allocations": ALLOCATION_PAYLOAD
      };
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
              "percentage": 0,
              "allocation_status": null,
              "date": "2022-04-06",
              "available_hours": 26,
              "available_percentage": 4
            }
          ]
        }]
      };
    }

    else if (path === 'workload/problems?user_ids=41&period=2022-04-24,2022-05-01&offset=0') {
      return {
        "problems": [],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path === 'workload/changes?user_ids=41&period=2022-04-24,2022-05-01&offset=0') {
      return {
        "changes": [],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path === 'workload/tickets?user_ids=41&period=2022-04-24,2022-05-01&offset=0') {
      return {
        "tickets": [],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path === 'workload/releases?user_ids=41&period=2022-04-24,2022-05-01&offset=0') {
      return {
        "releases": [],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path === 'workload/tasks?user_ids=41&period=2022-04-24,2022-05-01&offset=0') {
      return {
        "tasks": [],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path === 'workload/project-tasks?user_ids=41&period=2022-04-24,2022-05-01&offset=0') {
      return {
        "issues": [],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path === 'workload/users/1/assignment-metrics' || path === 'workload/users/91/assignment-metrics') {
      return {
        planned: 10,
        unplanned: 20
      }
    }
    else if (path.includes('workload/problems')) {
      return {
        "problems": GANTT_PAYLOAD,
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path.includes('workload/changes')) {
      return {
        "changes": GANTT_PAYLOAD,
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path.includes('workload/tickets')) {
      return {
        "tickets": GANTT_PAYLOAD,
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path.includes('workload/releases')) {
      return {
        "releases": GANTT_PAYLOAD,
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path.includes('workload/tasks')) {
      return {
        "tasks": GANTT_PAYLOAD,
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path.includes('workload/project-tasks')) {
      return {
        "issues": GANTT_PAYLOAD,
        "statuses": [
          {
            "label": "Open",
            "description": "This is the description for Open",
            "id": 1000000003,
            "name": "open",
            "status_category_id": 1,
            "estimatable": false,
            "default": true,
            "removable": false
          }
        ],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    } else if(path.includes('/itil/members')) {
			response = MOCK_RESPONSE;
		}
    else {
      let userAllocationFallback = [{ "allocation_minutes": 700, "item_count": 1, "percentage": 129, "allocation_status": 1, "date": "2023-03-27","available_hours": 26,"available_percentage": 4 }, { "allocation_minutes": 600, "item_count": 1, "percentage": 111, "allocation_status": 1, "date": "2023-03-28","available_hours": 26,"available_percentage": 4 }, { "allocation_minutes": 100, "item_count": 1, "percentage": 18, "allocation_status": 3, "date": "2023-03-29","available_hours": 26,"available_percentage": 4 }, { "allocation_minutes": 520, "item_count": 1, "percentage": 96, "allocation_status": 3, "date": "2023-03-30","available_hours": 26,"available_percentage": 4 }, { "allocation_minutes": 540, "item_count": 1, "percentage": 100, "allocation_status": 2, "date": "2023-03-31","available_hours": 26,"available_percentage": 4 }, { "allocation_minutes": 545, "item_count": 1, "percentage": 100, "allocation_status": 2, "date": "2023-04-01","available_hours": 26,"available_percentage": 4 },
      { "allocation_minutes": 545, "item_count": 1, "percentage": 100, "allocation_status": 2, "date": "2023-04-02","available_hours": 26,"available_percentage": 4 }];
      const startOfWeek = moment().startOf('week');
      userAllocationFallback = userAllocationFallback.map((allocation, index) => {
        return {
          ...allocation,
          date: startOfWeek.clone().add(index, 'day').format('YYYY-MM-DD'),
          status: 1
        }
      });
      response = { "user_allocations": [{"user_id":41, "allocations": userAllocationFallback } ]};
    }

    return resolve(response);
  },
  json() {
    return [];
  },
  host: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/` : '/api/_/'
})
module('Integration | Component | module-workloads/scheduler-chart', function (hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
  setupTranslations(hooks);
	setLocaleAndTimeZoneForMoment(hooks);

  hooks.beforeEach(async function () {
		stubCurrentAccount({
			features: ['fr_project', 'itil_modules']
		});
    stubCurrentUser({
      privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects', 'manage_group_members_workload', 'manage_project_members_workload']
    });
		let defaultParams =  { ...ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS, entity_filters:'problem,change,ticket,release,task,project_task' };
    this.model = { ...defaultParams, date: '2022-05-24,2022-05-01' };
    this.queryParams = { ...defaultParams, effort_view: 'item_assigned', date: '2022-04-24,2022-05-01' };
    this.hourQueryParams = { ...defaultParams, effort_view: 'hour', date: '2022-04-24,2022-05-01' };
    this.percentQueryParams = { ...defaultParams, effort_view: 'percent', date: '2022-04-24,2022-05-01' };
    await import('dhtmlx-scheduler');
    this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		this.owner.lookup('service:workload')
    this.set('resetFilter', () => {

    });
    this.owner.register('service:module-fields', MockService1);
		this.server.loadFixtures('users');
  })

	hooks.afterEach(function () {
		this.owner.destroy("service:current-user");
		this.owner.destroy("service:current-account");
		this.owner.destroy('service:fetch');
		this.owner.destroy('service:module-fields');
	});

  test('it renders Core Gantt', async function (assert) {
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @model={{this.model}} @toggleSlider={{this.resetFilter}} @currentView="week" @resetFilter={{this.resetFilter}} @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@isSliderOpen = {{false}}
											@showUnassignedItemSlider = {{false}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    assert.ok(Workload.schedulerChartContainer, 'Scheduler container rendered');
  });

	skip('it renders gantt bars ', async function (assert) {
		let schedulerService = this.owner.lookup('service:dhtmlx-scheduler');
		set(this, 'model.effort_view', 'percent');
		set(this, 'model.entity_filters', 'problem');
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart  @model={{this.model}} @currentView="week" @toggleUnassignedSlider={{this.resetFilter}} @toggleSlider={{this.resetFilter}} @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
		// close login user gantt
		schedulerService.closeSection('1');
		await timeout(5);
		// expand the section for user 91
		schedulerService._schedulerInstance.callEvent('onYScaleClick', [1, schedulerService._schedulerInstance.getSection('91')])
		// schedulerService.openSection('91');
		await waitFor('[data-section-id="91_count"]', { timeout: 1000 });
    assert.dom('[data-section-id="91_count"]').exists();
		let ganttBars = this.element.querySelector('.gantt-status');
    assert.dom(ganttBars).exists()
    let infoIcon = this.element.querySelector('.wlm-gantt-bar-info');
    await triggerEvent(infoIcon, 'mouseenter');
    let quickInfoSection = this.element.querySelector('.dhx_cal_quick_info');
    assert.dom(quickInfoSection).exists('Quick info hover exists');
    let infoHeader = this.element.querySelector('.gantt-info-status');
    assert.equal(infoHeader.innerText,'In Progress');
  });

  test('it resets incase of invalid route', async function (assert) {
    set(this, 'model.effort_view', 'percen');
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}} @toggleSlider={{this.resetFilter}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    set(this, 'model.effort_view', 'percent');
    set(this, 'model.entity_filters', 'chan');
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart  @toggleSlider={{this.resetFilter}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}
											@toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@isSliderOpen = {{false}}
											@showUnassignedItemSlider = {{false}}
											></ModuleWorkloads::SchedulerChart>
                     </div>`);
    set(this, 'model.entity_filters', 'change');
    set(this, 'model.filter', 'groups-view');
    set(this, 'model.group_ids', '');
    delete this.model.group_ids;
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@isSliderOpen = {{false}}
											@toggleSlider={{this.resetFilter}}
											@showUnassignedItemSlider = {{false}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    set(this, 'model.filter', 'projects-view');
    set(this, 'model.project_ids', '');
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@toggleSlider={{this.resetFilter}}
											@isSliderOpen = {{false}}
											@showUnassignedItemSlider = {{false}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    delete this.model.filter;
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@toggleSlider={{this.resetFilter}}
											@isSliderOpen = {{false}}
											@showUnassignedItemSlider = {{false}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    set(this, 'model.filter', 'peoples-view');
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@isSliderOpen = {{false}}
											@toggleSlider={{this.resetFilter}}
											@showUnassignedItemSlider = {{false}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    assert.ok(Workload.schedulerChartContainer, 'Scheduler container rendered with incorrect params');
  });

  test('it checks groups-view flow', async function (assert) {
    set(this, 'model.filter', 'groups-view');
    set(this, 'model.group_ids', '81,78');
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@isSliderOpen = {{false}}
											@showUnassignedItemSlider = {{false}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    await PeopleFilter.peopleFilterTrigger();
    assert.equal(PeopleFilter.selectedChoice[0].text, 'Change Team', 'Provided group selected');
  });


  test('it checks people-view flow', async function (assert) {
    set(this, 'model.filter', 'people-view');
    set(this, 'model.user_ids', '41,42');
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@isSliderOpen = {{false}}
											@showUnassignedItemSlider = {{false}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    await PeopleFilter.peopleFilterTrigger();
    assert.equal(PeopleFilter.selectedChoice[0].text, '1agent fiftytwo', 'Provided agent selected');
  });


  test('it checks projects flow', async function (assert) {
      set(this, 'model.filter', 'projects-view');
      set(this, 'model.project_ids', '1');
      await render(hbs`<div id="wlm-module-container">
                        <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@isSliderOpen = {{false}}
											@showUnassignedItemSlider = {{false}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                       </div>`);
      await PeopleFilter.peopleFilterTrigger();
      assert.ok(PeopleFilter.projectViewState, 'Projects filter should be checked');
  });




  test('it checks hour allocations', async function (assert) {
    set(this, 'model.filter', 'people-view');
    set(this, 'model.user_ids', '41,42');
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@isSliderOpen = {{false}}
											@showUnassignedItemSlider = {{false}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}
											></ModuleWorkloads::SchedulerChart>
                     </div>`);
    await Workload.effortSwitcherTrigger();
    assert.ok(Workload.effortSwitcherItemAssignedState, 'Item assigned is active');
  });
  test('it checks item assigned', async function (assert) {
    set(this, 'model.filter', 'people-view');
    set(this, 'model.user_ids', '41,42');
    await render(hbs`<div id="wlm-module-container"><ModuleWorkloads::SchedulerChart @model={{this.model}} @toggleSlider={{this.resetFilter}} @currentView="week" @resetFilter={{this.resetFilter}} @toggleUnassignedSlider={{this.resetFilter}} @userId = "" @isSliderOpen = {{false}} @showUnassignedItemSlider = {{false}}/></div>`);
		let workloadColumn = Workload.user34Workload.columns.objectAt(1);
		let mDate = moment(workloadColumn.colDate);
		let isHoliday = holiday_dates.includes(mDate.format('MMM DD'));
		let expectedCount = isHoliday ? '' : '0';
		assert.equal(workloadColumn.cellValue, expectedCount , `allocation count for date : ${workloadColumn.colDate} - should be ${expectedCount}`);
  });

  test('it resets selected filters', async function (assert) {
    set(this, 'model.filter', 'people-view');
    set(this, 'model.user_ids', '41,42');
    await render(hbs`<div id="wlm-module-container"><ModuleWorkloads::SchedulerChart @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}  @toggleSlider={{this.resetFilter}} @toggleUnassignedSlider={{this.resetFilter}} @userId = "" @isSliderOpen = {{false}} @showUnassignedItemSlider = {{false}} /></div>`);
    await PeopleFilter.peopleFilterResetTrigger();
    await PeopleFilter.peopleFilterTrigger();
    assert.notOk(PeopleFilter.peopleFilterOptionPresence, 'Selected choices are cleared');
  });

  test('it checks empty allocation', async function (assert) {
    set(this, 'model.filter', 'people-view');
    set(this, 'model.user_ids', '41');
    await render(hbs`<div id="wlm-module-container"><ModuleWorkloads::SchedulerChart @toggleSlider={{this.resetFilter}} @model={{this.model}} @toggleUnassignedSlider={{this.resetFilter}} @userId = "" @isSliderOpen = {{false}} @showUnassignedItemSlider = {{false}} @currentView="week" @resetFilter={{this.resetFilter}} /></div>`);
    await Workload.nextBtn();
		let workloadColumn = Workload.user41Workload.columns.objectAt(1);
		let mDate = moment(workloadColumn.colDate);
		let isHoliday = holiday_dates.includes(mDate.format('MMM DD'));
		let expectedCount = isHoliday ? '' : '0';
		assert.equal(workloadColumn.cellValue, expectedCount , `allocation count for date : ${workloadColumn.colDate} - should be ${expectedCount}`);
  });

  test('it checks percent allocation', async function (assert) {
    set(this, 'model.filter', 'people-view');
    set(this, 'model.user_ids', '41');
    await render(hbs`<div id="wlm-module-container"><ModuleWorkloads::SchedulerChart @toggleSlider={{this.resetFilter}} @model={{this.model}} @toggleUnassignedSlider={{this.resetFilter}} @userId = "" @isSliderOpen = {{false}} @showUnassignedItemSlider = {{false}} @currentView="week" @resetFilter={{this.resetFilter}} /></div>`);
    await Workload.effortSwitcherTrigger();
    await Workload.effortSwitcherPercentOptionTrigger();
		let workloadColumn = Workload.user41Workload.columns.objectAt(1);
		let mDate = moment(workloadColumn.colDate);
		let isHoliday = holiday_dates.includes(mDate.format('MMM DD'));
		let expectedCount = isHoliday ? '' : '0%';
		assert.equal(workloadColumn.cellValue, expectedCount , `allocation count for date : ${workloadColumn.colDate} - should be ${expectedCount}`);
  });

  test('it checks item assigned allocation', async function (assert) {
    set(this, 'model.filter', 'people-view');
    set(this, 'model.user_ids', '41');
    set(this,'model.effort_view','item_assigned');
    await render(hbs`<div id="wlm-module-container"><ModuleWorkloads::SchedulerChart @toggleSlider={{this.resetFilter}} @model={{this.queryParams}}  @toggleUnassignedSlider={{this.resetFilter}} @userId = "" @isSliderOpen = {{false}} @showUnassignedItemSlider = {{false}} @currentView="week" @resetFilter={{this.resetFilter}} /></div>`);
    await render(hbs`<div id="wlm-module-container"><ModuleWorkloads::SchedulerChart @model={{this.hourQueryParams}}  @toggleSlider={{this.resetFilter}} @toggleUnassignedSlider={{this.resetFilter}} @userId = "" @isSliderOpen = {{false}} @showUnassignedItemSlider = {{false}} @currentView="week" @resetFilter={{this.resetFilter}} /></div>`);
    await render(hbs`<div id="wlm-module-container"><ModuleWorkloads::SchedulerChart @model={{this.percentQueryParams}} @isSliderOpen = {{false}} @toggleUnassignedSlider={{this.resetFilter}} @toggleSlider={{this.resetFilter}} @currentView="week" @resetFilter={{this.resetFilter}} /></div>`);
    await Workload.effortSwitcherTrigger();
    await Workload.itemAssignedTrigger();
    await Workload.nextBtn();
		let workloadColumn = Workload.user41Workload.columns.objectAt(1);
		let mDate = moment(workloadColumn.colDate);
		let isHoliday = holiday_dates.includes(mDate.format('MMM DD'));
		let expectedCount = isHoliday ? '' : '0';
		assert.equal(workloadColumn.cellValue, expectedCount , `allocation count for date : ${workloadColumn.colDate} - should be ${expectedCount}`);
  });

  test('it checks timeline navigation', async function (assert) {
    set(this, 'model.filter', 'people-view');
    set(this, 'model.user_ids', '41');
    await render(hbs`<div id="wlm-module-container"><ModuleWorkloads::SchedulerChart @toggleSlider={{this.resetFilter}} @model={{this.model}} @toggleUnassignedSlider={{this.resetFilter}} @userId = "" @isSliderOpen = {{false}} @showUnassignedItemSlider = {{false}} @currentView="week" @resetFilter={{this.resetFilter}} /></div>`);
    await Workload.todayBtn();
    let currentDate = Workload.dateText[0];
    await Workload.prevBtn();
    await Workload.nextBtn();
    let afterToggleDate  =  Workload.dateText[0];
    assert.equal(currentDate.text, afterToggleDate.text, 'Week navigation validation');
  });

  test('it checks summary and entity changes', async function (assert) {
    set(this, 'model.filter', 'people-view');
    set(this, 'model.user_ids', '41');
    await render(hbs`<div id="wlm-module-container"><ModuleWorkloads::SchedulerChart @toggleSlider={{this.resetFilter}} @toggleUnassignedSlider={{this.resetFilter}} @userId = "" @isSliderOpen = {{false}} @showUnassignedItemSlider = {{false}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}} /></div>`);
    await click('[data-test-id="wlm-capacity-header-today"]');
    let changeSummaryView = Workload.dropdownTrigger[0];
    await changeSummaryView.click();
    await Workload.effortSwitcherHourOptionTrigger();
    await Workload.entityFilterDropdownTrigger();
    await Workload.applyEntityFilter();
    await changeSummaryView.click();
    assert.ok(Workload.effortSwitcherDropdown, 'Effort switcher dropdown exists');
  });

   test('it does not render gantt bars', async function (assert) {
    set(this, 'model.filter', 'people-view');
    set(this, 'model.user_ids', '41');
    set(this,'model.date','2022-05-11,2022-05-16')
    let schedulerService = this.owner.lookup('service:dhtmlx-scheduler');
    this.set('_schedulerInstance', schedulerService);
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}} @userId = "" @isSliderOpen = {{false}} @showUnassignedItemSlider = {{false}} @model={{this.model}} @toggleSlider={{this.resetFilter}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    this._schedulerInstance.openSection('41');
    let ganttBars = this.element.querySelector('.gantt-status');
    assert.dom(ganttBars).doesNotExist()
  });

  test('validates gantt bars render and summary toggle', async function (assert) {
    set(this, 'model.effort_view', 'percen');
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}} @toggleSlider={{this.resetFilter}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    let changeSummaryView = this.element.querySelectorAll('.ember-basic-dropdown-trigger')[0];
    await click(changeSummaryView);
    await Workload.effortSwitcherHourOptionTrigger();
    assert.dom('.wlm-gantt-empty-message').doesNotExist();
  });

  test('it shows a banner when user is assuming identity', async function (assert) {
    set(this, 'model.effort_view', 'percen');
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects', 'manage_group_members_workload', 'manage_project_members_workload'],
			isAssumedUser: true
		});
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}} @toggleSlider={{this.resetFilter}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
		let bannerContent = this.element.querySelector('[data-test-id="assumed-identity-banner-content"]').innerText;
    assert.equal(this.intl.t('fs.workload.assume_identity_project_message'),bannerContent,' Banner is shown');
  });

  test('it should show quick info on gantt hover or info card hover', async function (assert) {
    set(this, 'model.effort_view', 'percen');
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @toggleUnassignedSlider={{this.resetFilter}} @toggleSlider={{this.resetFilter}} @model={{this.model}} @currentView="week" @resetFilter={{this.resetFilter}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    let ganttBar = document.querySelector('[data-event-id="child_26_project_task"]');
    await triggerEvent(ganttBar, 'mouseenter');
    assert.dom('.dhx_cal_quick_info').exists();
    let quickInfoCard = document.querySelector('.dhx_cal_quick_info');
    await triggerEvent(quickInfoCard, 'mouseenter');
    assert.dom('.dhx_cal_quick_info').exists();
  });

  test('it should render only default options in effort switcher', async function (assert) {
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @model={{this.model}} @toggleSlider={{this.resetFilter}} @currentView="week" @resetFilter={{this.resetFilter}} @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@isSliderOpen = {{false}}
											@showUnassignedItemSlider = {{false}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    await click('[data-test-id="wlm-capacity-header-effort-switcher-trigger"]');
    assert.dom('.effort-switcher-dropdown .basic-dropdown-item').exists({ count: 5 });
  });

  test('it should render correct text for additional metric', async function (assert) {
    stubCurrentAccount({
			features: ['fr_project', 'itil_modules']
		});
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @model={{this.model}} @toggleSlider={{this.resetFilter}} @currentView="week" @resetFilter={{this.resetFilter}} @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@isSliderOpen = {{false}}
											@showUnassignedItemSlider = {{false}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    assert.dom('[data-test-id="additional-metric-label"]').hasTextContaining(this.intl.t('fs.workload.assignment.manage.week_workload'));
    await Workload.effortSwitcherTrigger();
    await Workload.effortAvailableHourSwitcherPercentOptionTrigger();
    assert.dom('[data-test-id="additional-metric-label"]').hasTextContaining(this.intl.t('fs.workload.assignment.manage.available_workload'));
  });

  test('it verifies calculation for workload count for timezone variation', async function (assert) {
    stubCurrentAccount({
			features: ['fr_project', 'itil_modules']
		});

    stubCurrentUser({
      privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects', 'manage_group_members_workload', 'manage_project_members_workload'],
      businessCalendar: BUSINESS_CALENDAR_DATA,
      timeZone : 'Jerusalem'
    });
    let schedulerService = this.owner.lookup('service:dhtmlx-scheduler');
    await render(hbs`<div id="wlm-module-container">
                      <ModuleWorkloads::SchedulerChart @model={{this.model}} @toggleSlider={{this.resetFilter}} @currentView="week" @resetFilter={{this.resetFilter}} @toggleUnassignedSlider={{this.resetFilter}}
											@userId = ""
											@isSliderOpen = {{false}}
											@showUnassignedItemSlider = {{false}}></ModuleWorkloads::SchedulerChart>
                     </div>`);
    // click on today
    await Workload.todayBtn();
    schedulerService.closeSection('1');
    schedulerService._schedulerInstance.callEvent('onYScaleClick', [1, schedulerService._schedulerInstance.getSection('41')]);
    await waitFor('[data-test-id="additional-metric-value"]', { timeout: 1000 });
    // Checks workload count metric
    assert.ok(Workload.metricsValue, '6');

    await Workload.effortSwitcherTrigger();
    await Workload.effortSwitcherHourOptionTrigger();
    // Checks workload hours metric
    assert.ok(Workload.metricsValue, '50h 5m');

    await Workload.effortSwitcherTrigger();
    await Workload.effortSwitcherPercentOptionTrigger();
    // Checks workload percentange metric.
    assert.ok(Workload.metricsValue, '111%');

    await Workload.effortSwitcherTrigger();
    await Workload.effortAvailableHourSwitcherPercentOptionTrigger();
    // Checks available hours metric.
    assert.ok(Workload.metricsValue, '11h 36m');

    await Workload.effortSwitcherTrigger();
    await Workload.effortAvailableHourPercentSwitcherPercentOptionTrigger();
    // Checks available work percentage metric.
    assert.ok(Workload.metricsValue, '25%');
  });

});

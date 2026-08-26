import Service from '@ember/service';
import ENV from 'freshservice/config/environment';
import Workload from 'freshservice/tests/pages/components/module-workloads/workload';
import { setupMirage } from "ember-cli-mirage/test-support";

import { resolve } from 'rsvp';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import sinon from "sinon";
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { task, timeout } from 'ember-concurrency';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS } from 'freshservice/constants/workload';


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

  setModuleFormFieldsMeta(moduleName, meta) {
    this[`${moduleName}FormFieldsMeta`] = meta || {};
  }

  getFormField = () => {
    return {
      choices: [
        { id: 1, value: 'Open' },
        { id: 2, value: 'Pending' },
        { id: 3, value: 'Resolved' }
      ]
    }
  }
}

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
		time_zone:'Chennai'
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
  }
]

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
    else if (path === '/itil/members?page=1&per_page=30') {
      response = MOCK_RESPONSE;
    }
    else if (path === 'groups?filter=my_agent_groups') {
      response = MOCK_RESPONSE;
    }
    else if(path === 'workload/users/1/assignment-metrics?entity_type=problem,change,ticket,release,task,project_task'){
      response = {"total":"6","unplanned":"3","overdue":"4"};
    }
    else if (path === 'workload/settings') {
      response = {
        'workload_settings': {
          'allocation_levels': {
            'low_workload': {
              'inclusive': false,
              'percentage': 80
            },
            'high_workload': {
              'inclusive': true,
              'percentage': 100
            }
          }
        }
      }
    }
    else if (path.includes('workload/problems')) {
      return {
        "problems": [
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
            "status_category": "in_progress",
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
          }
        ],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path.includes('workload/changes')) {
      return {
        "changes": [
          {
            "id": 23,
            "human_display_id": "CHN-6",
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
            "human_display_id": "CHN-7",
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
            "human_display_id": "CHN-8",
            "subject": "Test for Gannt",
            "status": 2,
            "priority": 1,
            "status_category": "in_progress",
            "planned_start_date": "2022-05-09T00:30:00+05:30",
            "planned_end_date": "2022-05-31T00:00:00+05:30",
            "change_type": 1,
            "agent_id": 41,
            "is_editable": true
          },
          {
            "id": 26,
            "human_display_id": "CHN-9",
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
            "human_display_id": "CHN-10",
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
            "human_display_id": "CHN-11",
            "subject": "Test for Done Gannt - 3",
            "status": 3,
            "priority": 1,
            "status_category": "delayed",
            "planned_start_date": "2022-05-09T01:00:00+05:30",
            "planned_end_date": "2022-05-13T00:15:00+05:30",
            "change_type": 1,
            "agent_id": 41,
            "is_editable": true
          }
        ],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path.includes('workload/tickets')) {
      return {
        "tickets": [
          {
            "id": 23,
            "human_display_id": "INC-6",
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
            "human_display_id": "INC-7",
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
            "human_display_id": "INC-8",
            "subject": "Test for Gannt",
            "status": 2,
            "priority": 1,
            "status_category": "in_progress",
            "planned_start_date": "2022-05-09T00:30:00+05:30",
            "planned_end_date": "2022-05-31T00:00:00+05:30",
            "change_type": 1,
            "agent_id": 41,
            "is_editable": true
          },
          {
            "id": 26,
            "human_display_id": "INC-9",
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
            "human_display_id": "INC-10",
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
            "human_display_id": "INC-11",
            "subject": "Test for Done Gannt - 3",
            "status": 3,
            "priority": 1,
            "status_category": "delayed",
            "planned_start_date": "2022-05-09T01:00:00+05:30",
            "planned_end_date": "2022-05-13T00:15:00+05:30",
            "change_type": 1,
            "agent_id": 41,
            "is_editable": true
          }
        ],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path.includes('workload/releases')) {
      return {
        "releases": [
          {
            "id": 23,
            "human_display_id": "REL-6",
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
            "human_display_id": "REL-7",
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
            "human_display_id": "REL-8",
            "subject": "Test for Gannt",
            "status": 2,
            "priority": 1,
            "status_category": "in_progress",
            "planned_start_date": "2022-05-09T00:30:00+05:30",
            "planned_end_date": "2022-05-31T00:00:00+05:30",
            "change_type": 1,
            "agent_id": 41,
            "is_editable": true
          },
          {
            "id": 26,
            "human_display_id": "REL-9",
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
            "human_display_id": "REL-10",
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
            "human_display_id": "REL-11",
            "subject": "Test for Done Gannt - 3",
            "status": 3,
            "priority": 1,
            "status_category": "delayed",
            "planned_start_date": "2022-05-09T01:00:00+05:30",
            "planned_end_date": "2022-05-13T00:15:00+05:30",
            "change_type": 1,
            "agent_id": 41,
            "is_editable": true
          }
        ],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if (path.includes('workload/tasks')) {
      return {
        "tasks": [
          {
            "id": 23,
            "human_display_id": "TSK-6",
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
            "human_display_id": "TSK-7",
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
            "human_display_id": "TSK-8",
            "subject": "Test for Gannt",
            "status": 2,
            "priority": 1,
            "status_category": "in_progress",
            "planned_start_date": "2022-05-09T00:30:00+05:30",
            "planned_end_date": "2022-05-31T00:00:00+05:30",
            "change_type": 1,
            "agent_id": 41,
            "is_editable": true
          },
          {
            "id": 26,
            "human_display_id": "TSK-9",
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
            "human_display_id": "TSK-10",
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
            "human_display_id": "TSK-11",
            "subject": "Test for Done Gannt - 3",
            "status": 3,
            "priority": 1,
            "status_category": "delayed",
            "planned_start_date": "2022-05-09T01:00:00+05:30",
            "planned_end_date": "2022-05-13T00:15:00+05:30",
            "change_type": 1,
            "agent_id": 41,
            "is_editable": true
          }
        ],
        "meta": {
          "has_next": false,
          "offset": 7
        }
      }
    }
    else if(path.includes('workload/project-tasks')){
      return {
      "issues": [
          {
              "id": 23,
              "human_display_id": "TSK-6",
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
              "human_display_id": "TSK-7",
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
              "human_display_id": "TSK-8",
              "subject": "Test for Gannt",
              "status": 2,
              "priority": 1,
              "status_category": "in_progress",
              "planned_start_date": "2022-05-09T00:30:00+05:30",
              "planned_end_date": "2022-05-31T00:00:00+05:30",
              "change_type": 1,
              "agent_id": 41,
              "is_editable": true
          },
          {
              "id": 26,
              "human_display_id": "TSK-9",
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
              "human_display_id": "TSK-10",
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
              "human_display_id": "TSK-11",
              "subject": "Test for Done Gannt - 3",
              "status": 3,
              "priority": 1,
              "status_category": "delayed",
              "planned_start_date": "2022-05-09T01:00:00+05:30",
              "planned_end_date": "2022-05-13T00:15:00+05:30",
              "change_type": 1,
              "agent_id": 41,
              "is_editable": true
          }
      ],
      "meta": {
          "has_next": false,
          "offset": 7
      }
}
    }
    else if (path.includes('workload/allocations?period=')) {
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
    return resolve(response);
  },
  json() {
    return [];
  },
  host: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/` : '/api/_/'
})

const emtpyFunction = () => { };
module('Integration | Component | module-workloads/capacity-view', function (hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);

  hooks.beforeEach(async function () {
    const stub = sinon.stub();
		stubCurrentAccount({
			features: ['fr_project', 'itil_modules']
		});
		stubCurrentUser({
			privileges: ['view_changes', 'view_problems', 'view_releases', 'manage_tickets', 'view_projects']
		});
    this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
    this.owner.register('service:module-fields', MockService1);
    await import('dhtmlx-scheduler');

    // To avoid lint error, due to the conflict with native window.scheduler API vs the one added by dhtmx add-on
    // eslint-disable-next-line compat/compat
    window.scheduler.plugins({
      timeline: true,
      treetimeline: true,
      quick_info: true
    });

    this.set('resetFilter', emtpyFunction);
    this.set('effortView', 'hour');
    this.set('currentView', 'week');
    this.set('selectedEntities', []);
    this.model = { ...ALLOCATION_MATRIX_DEFAULT_QUERY_PARAMS, entity_filters:'problem,change,ticket,release,task,project_task', date: '2022-04-24,2022-04-12' };
    this.set('onChangeView', emtpyFunction);
    this.set('todayClicked', emtpyFunction);
    this.set('prevClicked', emtpyFunction);
    this.set('nextClicked', emtpyFunction);
    this.set('currentView', 'people-view');

    this.setProperties({
      toggleSlider: stub,
      sliderType: stub,
      userId: stub,
      isSliderOpen: stub,
      isCellClick: stub
    })
  });

  test('it should render the header', async function (assert) {
      await render(hbs`<ModuleWorkloads::CapacityView @currentView={{this.currentView}} @model={{this.model}} @resetFilter={{this.resetFilter}} @toggleSlider={{this.toggleSlider}} @sliderType={{this.sliderType}} @userId={{this.userId}} @isSliderOpen={{this.isSliderOpen}} @isCellClick={{this.isCellClick}}></ModuleWorkloads::CapacityView>`);
      assert.ok(Workload.capacityHeader, 'Capacity header exists');
  });
});

import { module, test } from "qunit";
import { setupTest } from "ember-qunit";

const MOCK_DATA = {
  timerEventData: {
    "time_entry": {
      "agent_email": "agent@gmail",
      "agent_name": "agent name",
      "billable": false,
      "created_at": undefined,
      "custom_field": undefined,
      "executed_at": undefined,
      "id": 12,
      "it_task_id": undefined,
      "note": undefined,
      "start_time": undefined,
      "ticket_id": 123,
      "timer_running": false,
      "timespent": "0.00",
      "updated_at": undefined,
      "user_id": undefined
    }
  },
  timeEntryModel: { id: '12', agent: { email: 'agent@gmail', name: 'agent name' } },
  agentData: { email: 'agent@gmail', name: 'agent name' },
  departmentChoices: [{ id: 1, value: 'HR' }, { id: 2, value: 'IT' }],
  departmentChoicesOutput: { 1: 'HR', 2: 'IT' },
  customMultiselectFields: [
    {
      inputType: 'multi-select-dropdown-field',
      name: 'multiSelect',
      getChoices: [{ value: 'choice1', id: 1 }, { value: 'choice2', id: 2 }]
    },
    {
      inputType: 'power-select-dependent-field',
      fields: [{
        inputType: 'multi-select-dropdown-field',
        name: 'powerSelect',
        getChoices: [{ value: 'choice1', id: 1 }, { value: 'choice2', id: 2 }]
      }]
    }
  ],
  customMultiselectFieldsOutput: {
    multiSelect: {
      'choice1': 1,
      'choice2': 2
    },
    powerSelect: {
      'choice1': 1,
      'choice2': 2
    }
  },
  formSchemaHash: {
    'customFields.customDate': {
      inputType: 'date-time-split-field',
      label: 'customDate'
    },
    'customFields.dateOnly': {
      inputType: 'date-field',
      label: 'dateOnly'
    },
    'customFields.customCheck': {
      inputType: 'checkbox-field',
      label: 'customCheck'
    },
    'customFields.customMultiSelect': {
      inputType: 'multi-select-dropdown-field',
      label: 'customMultiSelect'
    },
    'customFields.customAutoComplete': {
      inputType: 'auto-complete',
      label: 'customAutoComplete'
    },
		'planned_start_date': {
      inputType: 'date-time-split-field',
      label: 'Planned Start Date'
    },
  },
  customMultiSelectNameIdMap: {
    'customFields.customMultiSelect': {
      'option1': 'multiSelect one',
      'option2': 'multiSelect two',
      'option3': 'multiSelect three',
      'option4': 'multiSelect four'
    }
  },
  sourceEventOutput: { old: '2', new: '1' },
  result:{
    dateOnly: {
      "dateOnly": {
        "new": "2022-11-27",
        "old": "2022-11-28"
      }
    },
    customCheckbox: {
      "customCheck": {
        "new": "true",
        "old": "false"
      }
    },
    customMultiselect: {
      "customMultiSelect": {
        "new": "multiSelect one,multiSelect two",
        "old": "multiSelect three,multiSelect four"
      }
    },
    customAutocompleteArray: {
      "customAutoComplete": {
        "new": "option1,option2",
        "old": "option3,option4"
      }
    },
    customAutocomplete: {
      "customAutoComplete": {
        "new": "option1",
        "old": ""
      }
    },
    departmentId: { name: 'customerSupport', value: '1' },
    ticketType: { name: 'incident', value: 'incident' },
    tags: { name: "", value: "tag1,tag2" },
    source: { name: "email", value: "2" }
  },
};

const modelSchema = {
  changedAttributes: () => {
    return {
      type: ['service_request', 'incident'],
      tags: [[], [{ value: 'tag1' }, { value: 'tag2' }]],
      departmentId: [2, 1],
      customFields: {},
      source: [1, 2],
    }
  },
  sourceName: 'email'
};

module("Unit | Service | Marketplace-Event-API", function (hooks) {
  setupTest(hooks);

  hooks.beforeEach(function(){
    this.eventApi = this.owner.lookup('service:marketplace-event-api');
  });

  test('it exists', function (assert) {
    assert.ok(this.eventApi);
  });

  test('preparePropertyUpdates test', function (assert) {
    let departmentIdNameMap = { '1': 'customerSupport' };
    let result = this.eventApi.preparePropertyUpdates(modelSchema, departmentIdNameMap);
    assert.deepEqual(result['department_id'], MOCK_DATA.result.departmentId);
    assert.deepEqual(result['ticket_type'], MOCK_DATA.result.ticketType);
    assert.deepEqual(result['tags'], MOCK_DATA.result.tags);
    assert.deepEqual(result['source'], MOCK_DATA.result.source);
  });

  test('prepareEventData test', function (assert) {
    const moment = this.owner.lookup('service:moment');
    let formSchemaHash = MOCK_DATA.formSchemaHash;
    let result = this.eventApi.prepareEventData('source', 1, 2);
    assert.deepEqual(result, MOCK_DATA.sourceEventOutput, 'source changed event');
    result = this.eventApi.prepareEventData('customFields.customDate', '2022-11-27T10:30:00.000Z', '2022-11-27T10:10:00.000Z', formSchemaHash);
    let oldDate = moment.moment('2022-11-27T10:10:00.000Z').format();
    let newDate = moment.moment('2022-11-27T10:30:00.000Z').format();
    assert.deepEqual(result, {
      "customDate": {
        "new": newDate,
        "old": oldDate
      },
    }, 'custom date changed event ');
    result = this.eventApi.prepareEventData('customFields.dateOnly', '2022-11-27', '2022-11-28', formSchemaHash);
    assert.deepEqual(result, MOCK_DATA.result.dateOnly, 'custom date only changed event');
    result = this.eventApi.prepareEventData('customFields.customCheck', 'true', 'false', formSchemaHash);
    assert.deepEqual(result, MOCK_DATA.result.customCheckbox, 'custom checkbox changed event');
    result = this.eventApi.prepareEventData('customFields.customMultiSelect', ['option1', 'option2'], ['option3', 'option4'], formSchemaHash, MOCK_DATA.customMultiSelectNameIdMap);
    assert.deepEqual(result, MOCK_DATA.result.customMultiselect, 'custom multiselect changed event');
    result = this.eventApi.prepareEventData('customFields.customAutoComplete', [{ id: 'option1' }, { id: 'option2' }], [{ id: 'option3' }, { id: 'option4' }], formSchemaHash, MOCK_DATA.customMultiSelectNameIdMap);
    assert.deepEqual(result, MOCK_DATA.result.customAutocompleteArray, 'custom autocomplete with array of options changed event');
    result = this.eventApi.prepareEventData('customFields.customAutoComplete', { id: 'option1' }, null, formSchemaHash, MOCK_DATA.customMultiSelectNameIdMap);
    assert.deepEqual(result, MOCK_DATA.result.customAutocomplete, 'custom auto complete changed event');

		let oldPlannedStartDate = moment.moment('2022-11-27T10:10:00.000Z').format();
    let newPlannedStartDate = moment.moment('2022-11-27T10:30:00.000Z').format();
		result = this.eventApi.prepareEventData('plannedStartDate', '2022-11-27T10:30:00.000Z', '2022-11-27T10:10:00.000Z', formSchemaHash);
    assert.deepEqual(result, {
			'new': newPlannedStartDate,
			'old': oldPlannedStartDate
		}, 'Planned start changed event');
  });

  test('prepareCustomMultiselectMap test', function (assert) {
    let fields = MOCK_DATA.customMultiselectFields;
    let result = this.eventApi.prepareCustomMultiselectMap(fields);
    assert.deepEqual(result, MOCK_DATA.customMultiselectFieldsOutput);
  });

  test('prepareDepartmentMap test', function (assert) {
    let result = this.eventApi.prepareDepartmentMap({
      choices: MOCK_DATA.departmentChoices
    });
    assert.deepEqual(result, MOCK_DATA.departmentChoicesOutput);
  });

  test('getTimerEventData test', function (assert) {
    let timeEntryModel = MOCK_DATA.timeEntryModel;
    let timeEntryUnderscoredObj = {};
    let agentData = MOCK_DATA.agentData;
    let result = this.eventApi.getTimerEventData(timeEntryModel, timeEntryUnderscoredObj, '123', agentData, 'ticket');
    assert.deepEqual(result, MOCK_DATA.timerEventData);
    delete timeEntryModel['agent'];
    result = this.eventApi.getTimerEventData(timeEntryModel, timeEntryUnderscoredObj, '123', agentData, 'ticket');
    assert.deepEqual(result, MOCK_DATA.timerEventData);
  });

	/**
	 * This is a special use case in new MSP offering, where we dynamically changing the normal dropdown to
	 * Client Autocomplete dropdown. That switch will be done based on the flag switchToAutocomplete.
	 */
	test('prepareEventData handles workspace_id with switchToAutocomplete and render-component', function (assert) {
		const property = 'workspace_id';
		const oldValue = null;
		const newValue = { id: 4, name: 'Horizon Digital' };
		const formSchemaHash = {
			'workspace_id': { switchToAutocomplete: true, inputType: 'render-component' }
		};

		const result = this.eventApi.prepareEventData(property, newValue, oldValue, formSchemaHash);

		assert.deepEqual(result, {
				new: '4',
				old: ''
			}, 'prepareEventData correctly formats workspace_id changes');
	});

});

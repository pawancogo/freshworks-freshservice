import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { getIncidentsDisabledMsg, ALERT_ACTIVITIES_UTILS, generatePayloadLabels } from 'freshservice/utils/ams-utils';

module('Unit | Utils | ams-utils', function(hooks) {
  setupTest(hooks);
  setupTranslations(hooks);

  test('it returns the corresponding message when incident type is disabled', function(assert) {

    const currentAccountMock = {
      isCurrentWsIncidentEnabled: function() {
        return false;
      }
    };

    const eventType = 'fs.ams.workspace.alert_rules_banner_msgs.actions';
    const translatedEvent = this.intl.t(eventType);

    const result = getIncidentsDisabledMsg(this.intl, currentAccountMock, eventType);

    assert.equal(result, this.intl.t('fs.ams.workspace.alert_rules_banner_msgs.mi_inc_disabled',{events:translatedEvent}));
  });

  test('it returns the corresponding message when major incident type is disabled', function(assert) {

    const currentAccountMock = {
      isCurrentWsIncidentEnabled: function() {
        return true;
      }
    };

    const eventType = 'fs.ams.workspace.alert_rules_banner_msgs.alert_rules';
    const translatedEvent = this.intl.t(eventType);

    const result = getIncidentsDisabledMsg(this.intl, currentAccountMock, eventType);

    assert.equal(result, this.intl.t('fs.ams.workspace.alert_rules_banner_msgs.mi_disabled',{events:translatedEvent}));
  });

	test('it return the orchestration triggered child worklow activities', function(assert) {
    const childOrcestrationActivityMock = {
      "type": "alert_automator_execution",
      "actor": {
          "id": 0,
          "name": "System",
          "type": 0
      },
      "timestamp": 1741617245677,
      "child_actions": [
          {
              "type": "orchestration_triggered",
              "actor": {
                  "id": 0,
                  "name": "System",
                  "type": 0
              },
              "timestamp": 1741617245677,
              "child_actions": [],
              "changes": {},
              "meta_info": {
                  "orchestration": {
                      "resume_time": null,
                      "node_name": "slack_-_orch",
                      "node_action": "lookupUserByEmail",
                      "status": "true"
                  }
              }
          }
      ],
      "changes": {},
      "meta_info": {
          "workflow": {}
      }
    }

    const alertAutomatorExecution = ALERT_ACTIVITIES_UTILS["alert_automator_execution"];

    const result = alertAutomatorExecution.call(this, childOrcestrationActivityMock);

    assert.equal(result.data.list[0], this.intl.t('fs.ams.activities.events.workflow.orchestration_triggered', {
      app_action: 'lookupUserByEmail',
      app_name: 'slack_-_orch',
      user: '<b>System</b>'
    }));
	})

  test('it return the custom field triggered child worklow activities', async function(assert) {
    const customFieldActivityMock = {
    "type": "alert_automator_execution",
    "actor": {
        "id": 0,
        "name": "System",
        "type": 0
    },
    "timestamp": 1753598598873,
    "child_actions": [
        {
            "type": "alert_custom_fields_change",
            "actor": {
                "id": 0,
                "name": "System",
                "type": 0
            },
            "timestamp": 1753598598873,
            "child_actions": [],
            "changes": {
                "custom_fields": [
                    null,
                    [
                        {
                            "name": "custom_text_001",
                            "column_name": "cf_str_02",
                            "label": "custom_text_001",
                            "id": "f857dd2e-025b-40b5-9d75-f456d8ac49b7",
                            "type": "text",
                            "value": "url_test"
                        },
                        {
                            "name": "global_uel",
                            "column_name": "gf_text_02",
                            "label": "global uel",
                            "id": "4e71a1c3-1103-4e7d-a736-4329426e8ffa",
                            "type": "url",
                            "value": "url_test"
                        }
                    ]
                ]
            },
            "meta_info": {}
        }
      ],
      "changes": {},
      "meta_info": {
          "workflow": {}
      }
    }

    const alertAutomatorExecution = ALERT_ACTIVITIES_UTILS["alert_automator_execution"];

    const result = alertAutomatorExecution.call(this, customFieldActivityMock);

    assert.equal(result.data.list[0], this.intl.t('fs.ams.activities.events.alert.alert_custom_text_change', {
      label: 'custom_text_001'
    }));
    assert.equal(result.data.list[1], this.intl.t('fs.ams.activities.events.alert.alert_custom_fields_change', {
      label: 'global uel',
      value: 'url_test'
    }));

  });

	test('it should test generatePayloadLabels', function(assert) {
		const complexPayload = {
			simple: 'value',
			'field 1': {
					nested: {
							deeper: 42
					},
					arr: [1, { inside: 'x' }]
			},
			arrayProp: ['a', { o: 1 }]
		};

		const complexResult = generatePayloadLabels(complexPayload);
		assert.deepEqual(complexResult, {
			simple: 'value',
			'"field 1".nested.deeper': 42,
			'"field 1".arr[0]': 1,
			'"field 1".arr[1].inside': 'x',
			'arrayProp[0]': 'a',
			'arrayProp[1].o': 1
		}, 'flattens complex object with quoted keys, nested objects & arrays');

		// Root array payload (early return branch)
		const rootArray = ['x', { a: { b: 2 }, list: [{ c: 3 }, 4] }];
		const rootArrayResult = generatePayloadLabels(rootArray);
		assert.deepEqual(rootArrayResult, {
			'[0]': 'x',
			'[1].a.b': 2,
			'[1].list[0].c': 3,
			'[1].list[1]': 4
		}, 'flattens root array with mixed item types');

		// Primitive (non-object / non-array) → empty object
		assert.deepEqual(generatePayloadLabels('primitive'), {}, 'primitive returns empty object');
		assert.deepEqual(generatePayloadLabels(null), {}, 'null returns empty object');
	})
});

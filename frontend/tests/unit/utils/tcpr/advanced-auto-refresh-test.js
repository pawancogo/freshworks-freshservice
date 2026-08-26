import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

import tickets from 'freshservice/mirage/fixtures/tickets';
import changes from 'freshservice/mirage/fixtures/changes';
import { handleSpecialDefaultFields, compareDraftUpdateValues } from 'freshservice/utils/tcpr/advanced-auto-refresh';

module('Unit | Utils | tcpr/advanced-auto-refresh', function(hooks) {
  setupTest(hooks);

  test('[AAR]: handleSpecialDefaultFields method should add additional data for special fields in ticket module', function(assert) {
    let storePayload = {
      id: 12
    };
    const resetStore = () => {
      storePayload = { id: 12 };
    };

  let module = 'ticket';

    const rtsPayload = {
      extra: {
        status_updated_at: '2024-04-09T10:30:00+00:00',
        sla_timer_stopped_at: '2024-04-12T15:45:00+00:00',
        resolved_at: '',
        closed_at: '',
        resolution_time_taken: '1hrs 38mins',
        model_changes: {
          status: [null, 1],
          status_name: [null, 'Open'],
          department_id: [null, 1],
          department_name: [null, 'IT'],
          ticket_tags: ['*', ['tag2','tag4', 'tag3']],
          planned_effort: ['1h', 'none']
        }
      }
    };
    const isDeptSearchEnabled = true;
    const store = this.owner.lookup('service:store');
    const record = store.createRecord('ticket', tickets[0]);

    handleSpecialDefaultFields(module, 'status', storePayload, rtsPayload, isDeptSearchEnabled, store);
    assert.deepEqual(storePayload, {
      id: 12,
      summary_status: {
        id: 1,
        name: 'Open'
      },
      resolution_time_taken: '1hrs 38mins',
      stats: {
        ...record.stats,
        ...{
          status_updated_at: '2024-04-09T10:30:00+00:00',
          stopped_since: '2024-04-12T15:45:00+00:00',
          resolved_at: null,
          closed_at: null
        }
      }
    }, 'summary_status added to storePayload');

    resetStore();

    handleSpecialDefaultFields(module, 'department_id', storePayload, rtsPayload, isDeptSearchEnabled, store);
    assert.deepEqual(storePayload, {
      id: 12,
      department: {
        id: 1,
        name: 'IT'
      }
    }, 'department added to storePayload');

    resetStore();

    handleSpecialDefaultFields(module, 'tags', storePayload, rtsPayload, isDeptSearchEnabled, store);
    assert.deepEqual(storePayload, {
      id: 12,
      tags: [{ name: 'tag2' }, { name: 'tag4' }, { name: 'tag3' }]
    }, 'tags added to storePayload');

    resetStore();

    storePayload['planned_effort'] = 'none';
    handleSpecialDefaultFields(module, 'planned_effort', storePayload, rtsPayload, isDeptSearchEnabled, store);
    assert.deepEqual(storePayload, {
      id: 12,
      planned_effort: null
    }, 'planned_effort updated in storePayload');
  });

  test('[AAR]: handleSpecialDefaultFields method should add additional data for special fields in change module', function (assert) {
    let storePayload = {
      id: 1
    };
    const resetStore = () => {
      storePayload = { id: 1 };
    };

    let module = 'change';

    const rtsPayload = {
      extra: {
        model_changes: {
          status: [null, 6],
          status_name: [null, 'Closed'],
          approval_status: ['*', { id: 1 }],
        },
        model_properties: { approval_status: { id: 0 } }
      }
    };
    const isDeptSearchEnabled = true;
    const store = this.owner.lookup('service:store');
    store.createRecord('change', changes[0]);

    resetStore();

    handleSpecialDefaultFields(module, 'approval_status', storePayload, rtsPayload, isDeptSearchEnabled, store);
    assert.deepEqual(storePayload, {
      id: 1,
      approval_status: 1
    });

    resetStore();

    storePayload.status = 6;
    handleSpecialDefaultFields(module, 'status', storePayload, rtsPayload, isDeptSearchEnabled, store);
    assert.deepEqual(storePayload, {
      id: 1,
      approval_status: 0,
      status: 6,
      summary_status: {
        id: 6,
        name: 'Closed'
      },
      stats: {
        status_updated_at: null,
        stopped_since: null,
        resolved_at: null,
        closed_at: null
      }
    });
  });

  test('[AAR]: compareDraftUpdateValues method should return true for all types of fields when draft and update are same', function (assert) {
    let dateOnlyField = { fieldType: 'custom_date', dateOnly: true };
    let dateTimeField = { fieldType: 'custom_date' };
    let multiLookupField = { fieldType: 'custom_multi_lookup' };
    let multiSelectField = { fieldType: 'custom_multi_select_dropdown' };
    let tagField = { fieldType: 'default_tags' };
    let lookupField = { fieldType: 'custom_lookup' };

    let sameValues = {
      dateTimeField: ['2024-04-09T10:30:00+00:00', '2024-04-09T10:30:00+00:00'],
      dateOnlyField: ['2024-04-09', '2024-04-09'],
      multiLookupField: [[{ id: 1 }, { id: 2 }], [{ id: 2 }, { id: 1 }]],
      multiSelectField: [[1, 2], [2, 1]],
      tagField: [[{ value: 'tag1' }, { value: 'tag2' }], [{ name: 'tag2' }, { name: 'tag1' }]],
      lookupField: [13, 13]
    };

    assert.false(compareDraftUpdateValues(...sameValues.dateTimeField, dateTimeField), 'compareDraftUpdateValues for dateTimeField should return false');
    assert.false(compareDraftUpdateValues(...sameValues.dateOnlyField, dateOnlyField), 'compareDraftUpdateValues for dateOnlyField should return false');
    assert.false(compareDraftUpdateValues(...sameValues.multiLookupField, multiLookupField), 'compareDraftUpdateValues for multiLookupField should return false');
    assert.false(compareDraftUpdateValues(...sameValues.multiSelectField, multiSelectField), 'compareDraftUpdateValues for multiSelectField should return false');
    assert.false(compareDraftUpdateValues(...sameValues.tagField, tagField), 'compareDraftUpdateValues for tagField should return false');
    assert.false(compareDraftUpdateValues(...sameValues.lookupField, lookupField), 'compareDraftUpdateValues for lookupField should return false');

    let differentValues = {
      dateTimeField: ['2024-03-09T10:30:00+00:00', '2024-04-09T10:30:00+00:00'],
      dateOnlyField: ['2024-05-09', '2024-04-09'],
      multiLookupField: [[{ id: 3 }, { id: 2 }], [{ id: 2 }, { id: 4 }]],
      multiSelectField: [[4, 5], [2, 1]],
      tagField: [[{ value: 'tag1' }, { value: 'tag2' }], [{ name: 'tag2' }, { name: 'tag3' }]],
      lookupField: [14, 15]
    };

    assert.true(compareDraftUpdateValues(...differentValues.dateTimeField, dateTimeField), 'compareDraftUpdateValues for dateTimeField should return true');
    assert.true(compareDraftUpdateValues(...differentValues.dateOnlyField, dateOnlyField), 'compareDraftUpdateValues for dateOnlyField should return true');
    assert.true(compareDraftUpdateValues(...differentValues.multiLookupField, multiLookupField), 'compareDraftUpdateValues for multiLookupField should return true');
    assert.true(compareDraftUpdateValues(...differentValues.multiSelectField, multiSelectField), 'compareDraftUpdateValues for multiSelectField should return true');
    assert.true(compareDraftUpdateValues(...differentValues.tagField, tagField), 'compareDraftUpdateValues for tagField should return true');
    assert.true(compareDraftUpdateValues(...differentValues.lookupField, lookupField), 'compareDraftUpdateValues for lookupField should return true');
  });

});

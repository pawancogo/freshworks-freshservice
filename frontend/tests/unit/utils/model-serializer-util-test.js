import { module, test } from 'qunit';
import {SERIALIZE_MODEL_TO_UNEDERSCORED_OBJECT} from 'freshservice/utils/model-serializer-util'
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTest } from 'ember-qunit';

module('Unit | Utility | model-serializer', function(hooks) {
  setupTest(hooks);
  setupMirage(hooks);
  
  class Moment{
    time=null;
    moment(t){
      this.time = t;
      return this;
    }
    format(){
      return this.time;
    }
  }


  test('serialize models to underscored object', async function(assert) {
    let moment = new Moment();
    let store = this.owner.lookup('service:store');
    let record = await store.createRecord('time-entry', {
      createdAt: '2022-05-20T11:08:09+05:30',
      updatedAt: '2022-05-20T11:08:09+05:30',
      startTime: '2022-05-20T11:08:09+05:30',
      billable: true,
      timeSpent: '11:00',
      note: 'abcd',
      customFields: {
        customText: 'custom text'
      }
    });
    let result = SERIALIZE_MODEL_TO_UNEDERSCORED_OBJECT(record, moment);
    assert.equal(result.created_at, '2022-05-20T11:08:09+05:30');
    assert.equal(result.time_spent, '11:00');
    assert.true(typeof result.custom_fields === 'object');
  });
});

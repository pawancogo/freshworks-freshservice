import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

const mockSnapshot = (queryHash) => ({
	id: '1',
	attributes: {
		query_hash: queryHash
	},
	record: {
		queryHash
	},
	eachAttribute(callback) {
		Object.keys(this.attributes).forEach((key) => callback(key));
	},
	changedAttributes() {
		return {};
	},
	eachRelationship() {
		// Assuming no relationships for this test
	}
});


module('Unit | Serializer | alert-filter', function(hooks) {
  setupTest(hooks);

	hooks.beforeEach(async function() {
		stubCurrentAccount();
		this.store = this.owner.lookup('service:store');
    this.serializer = this.store.serializerFor('alert-filter');
		this.moment = this.owner.lookup('service:moment');
		this.moment.setLocale('en');
		this.moment.setTimeZone('Asia/Kolkata');
	});

  test('it serializes correctly', function(assert) {
		const startDate = '2024-01-01';
		const endDate = '2024-01-31';

		const queryHash = [{
				condition: 'occurrence_time',
				value: { from: startDate, to: endDate }
			},
			{
				condition: 'status',
				value: 'open'
			}];

    // Mock snapshot and options
    const snapshot = mockSnapshot(queryHash);

    const serialized = this.serializer.serialize(snapshot, {});

    assert.deepEqual(serialized.query_hash, [
      {
        condition: 'occurrence_time',
        value: {
					from: this.moment.moment(startDate).format('YYYY-MM-DDTHH:mm:ssZ'),
					to: this.moment.moment(endDate).format('YYYY-MM-DDTHH:mm:ssZ') }
      },
      {
        condition: 'status',
        value: 'open'
      }
    ], 'Date conditions are formatted correctly');
  });

	test('it serializes correctly (when occurrence_date does not have from and to)', function(assert) {
		const queryHash = [{
			condition: 'occurrence_time',
			value: 'last_7_days',
			operator: 'is'
		}];

    // Mock snapshot and options
    const snapshot = mockSnapshot(queryHash);

		const serialized = this.serializer.serialize(snapshot, {});
		assert.deepEqual(serialized.query_hash, queryHash, 'Passed query hash is same as serialized query hash');
	});
});

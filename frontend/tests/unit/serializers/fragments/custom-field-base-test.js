import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | fragments/custom field base', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    this.serializer = this.store.serializerFor('fragments/custom-field-base');
  });

  hooks.afterEach(async function () {
    this.owner.destroy('service:store');
  });

  test('it serializes hasMany relationships with IDs', function(assert) {
    const mockSnapshot =  {
      id: '1',
      attributes: {},
      relationships: {
        attachments: {
          kind: 'hasMany',
          data: [{ id: '101', type: 'attachment' }, { id: '102', type: 'attachment' }]
        }
      },
      attr(key) {
        return this.attributes[key];
      },
      eachAttribute(callback) {
        Object.keys(this.attributes).forEach(key => callback(key, {}));
      },
      eachRelationship(callback) {
        Object.keys(this.relationships).forEach(key => {
          let relationship = this.relationships[key];
          callback(key, relationship);
        });
      },
      hasMany(key) {
        let relationship = this.relationships[key];
        if (relationship && relationship.kind === 'hasMany') {
          return relationship.data.map(rel => rel.id);
        }
        return [];
      },
      changedAttributes() {
        return {};
      }
    };

    const serializedData = this.serializer.serialize(mockSnapshot, {});
    const expectedSerializedData = {
      attachments: ['101', '102']
    };

    assert.deepEqual(serializedData, expectedSerializedData, 'hasMany relationships are serialized as IDs as expected');
  });
});

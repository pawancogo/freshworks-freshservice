import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { AMS_NAMESPACE } from 'freshservice/constants/ams/common';

module('Unit | Adapter | alert-filter', function(hooks) {
  setupTest(hooks);

	hooks.beforeEach(function () {
		this.adapter = this.owner.lookup('adapter:alert-filter');
		this.model = {
			id: '123',
			name: 'alert'
		};
	});

  test('host getter returns the correct URL', function(assert) {
    const expectedHost = `/api/_/${AMS_NAMESPACE}`;
    assert.equal(this.adapter.host, expectedHost, 'The host URL is correct');
  });

  test('urlForFindRecord returns the correct URL with fetchUnSavedLegacyFilter option', function(assert) {
    const snapshot = {
      adapterOptions: {
        fetchUnSavedLegacyFilter: true
      }
    };
    const expectedUrl = `${this.adapter.host}/${this.model.name}s/${this.model.id}?unsaved_filter=true`;
    const actualUrl = this.adapter.urlForFindRecord(this.model.id, this.model.name, snapshot);
    assert.equal(actualUrl, expectedUrl, 'The URL with fetchUnSavedLegacyFilter is correct');
  });

  test('"urlForFindRecord" invokes the super method when fetchUnSavedLegacyFilter is not provided.', function(assert) {
    const superUrl = `${this.adapter.host}/${this.model.name}s/${this.model.id}`;

    // Mock the super method
    this.adapter._super = function() {
      return superUrl;
    };

    const actualUrl = this.adapter.urlForFindRecord(this.model.id, this.model.name, {});
    assert.equal(actualUrl, superUrl, 'The URL without fetchUnSavedLegacyFilter calls super');
  });
});

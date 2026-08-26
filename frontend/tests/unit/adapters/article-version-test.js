import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Adapter | article version', function (hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let adapter = this.owner.lookup('adapter:article-version');
    assert.ok(adapter);
  });

  test('urlForQuery returns correct URL with host', function(assert) {
    const adapter = this.owner.lookup('adapter:article-version');
    adapter.host = 'https://api.example.com';
    
    const query = {
      adapterOptions: {
        articleId: '123'
      }
    };

    const url = adapter.urlForQuery(query);
    assert.strictEqual(
      url,
      'https://api.example.com/solutions/articles/123/versions',
      'URL is correctly formatted with host'
    );

    const urlWithRequestType = adapter.buildURL('article-version', '123', {}, 'restore');
    assert.strictEqual(
      urlWithRequestType,
      'https://api.example.com/solutions/articles/versions/123',
      'URL is correctly formatted with request type'
    );
  });

  test('buildURL correctly formats URL for different operations', function(assert) {
    const adapter = this.owner.lookup('adapter:article-version');
    adapter.host = 'https://api.example.com';

    const findRecordUrl = adapter.buildURL('article-version', '123', null, 'findRecord');
    assert.strictEqual(
      findRecordUrl,
      'https://api.example.com/solutions/articles/versions/123',
      'findRecord URL is correctly formatted'
    );

    const createRecordUrl = adapter.buildURL('article-version', null, null, 'createRecord');
    assert.strictEqual(
      createRecordUrl,
      'https://api.example.com/solutions/articles/versions',
      'createRecord URL is correctly formatted'
    );

    const updateRecordUrl = adapter.buildURL('article-version', '123', null, 'updateRecord');
    assert.strictEqual(
      updateRecordUrl,
      'https://api.example.com/solutions/articles/versions/123',
      'updateRecord URL is correctly formatted'
    );
  });

  test('namespace is correctly set', function(assert) {
    const adapter = this.owner.lookup('adapter:article-version');
    assert.strictEqual(
      adapter.namespace,
      'solutions',
      'namespace is set to solutions'
    );
  });
});
import { module, test } from 'qunit';
import resolveHostForLinks from 'freshservice/utils/resolve-host';

module('Unit | Utility | resolve-host', function () {
  test('it resolves host URLs for specified keys', function (assert) {
    const data = {
      link1: '/path1',
      link2: '/path2',
      otherKey: 'value',
    };
    const keysToResolve = ['link1', 'link2'];
    const fetchService = { host: 'https://example.com' };

    const result = resolveHostForLinks(data, keysToResolve, fetchService);

    assert.deepEqual(result, {
      link1: 'https://example.com/path1',
      link2: 'https://example.com/path2',
      otherKey: 'value',
    }, 'The host URLs are correctly resolved for the specified keys.');
  });

  test('it skips keys that are not in the data object', function (assert) {
    const data = {
      link1: '/path1',
    };
    const keysToResolve = ['link1', 'link2'];
    const fetchService = { host: 'https://example.com' };

    const result = resolveHostForLinks(data, keysToResolve, fetchService);

    assert.deepEqual(result, {
      link1: 'https://example.com/path1',
    }, 'Keys not present in the data object are skipped.');
  });

  test('it handles empty data and keysToResolve gracefully', function (assert) {
    const data = {};
    const keysToResolve = [];
    const fetchService = { host: 'https://example.com' };

    const result = resolveHostForLinks(data, keysToResolve, fetchService);

    assert.deepEqual(result, {}, 'Empty data and keysToResolve result in an empty object.');
  });

  test('it does not modify the original data object', function (assert) {
    const data = {
      link1: '/path1',
    };
    const keysToResolve = ['link1'];
    const fetchService = { host: 'https://example.com' };

    const originalData = { ...data };
    resolveHostForLinks(data, keysToResolve, fetchService);

    assert.deepEqual(data, originalData, 'The original data object is not modified.');
  });
});
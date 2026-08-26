import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Adapter | workspace', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.adapter = this.owner.lookup('adapter:workspace');
		this.model = {
			id: '2',
			name: 'IT'
		};
	});

	test('Host getter should returns the correct URL', function (assert) {
		const expectedHost = '/api/_';
		assert.equal(this.adapter.host, expectedHost, 'The host URL should be correct');
	});

	test('urlForQuery should returns the correct URL with modulePlural and moduleId option', function (assert) {
		const MODULE_PLURAL = 'portals';
		const MODULE_ID = 1;
		const query = {
			per_page: 30,
			page: 1,
			adapterOptions: {
				modulePlural: MODULE_PLURAL,
				moduleId: MODULE_ID
			}
		};
		const expectedUrl = `${this.adapter.host}/${MODULE_PLURAL}/${MODULE_ID}/workspaces`;
		const actualUrl = this.adapter.urlForQuery(query, 'workspace');
		assert.equal(actualUrl, expectedUrl, 'Should form the URL with passed modulePlural and moduleId');
	});

	test('urlForQuery should returns the correct URL without moduleId if not passed', function (assert) {
		const query = {
			per_page: 30,
			page: 1
		};
		const expectedUrl = `${this.adapter.host}/workspaces`;
		const actualUrl = this.adapter.urlForQuery(query, 'workspace');
		assert.equal(actualUrl, expectedUrl, 'Should form the URL without moduleId');
	});
});

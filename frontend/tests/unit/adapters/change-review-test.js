import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Unit | Adapter | change review', function(hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		this.adapter = this.owner.lookup('adapter:change-review');
		this.adapter.host = 'http://example.com';
		this.sinon = getSinonContext();
	});

	// Replace this with your real tests.
	test('buildURL for createRecord returns the correct URL', function(assert) {
		const snapshot = {
			adapterOptions: {
				moduleName: 'change',
				moduleId: '123'
			}
		};

		const expectedUrl = 'http://example.com/changes/123/review';
		const url = this.adapter.buildURL('change-review', null, snapshot, 'createRecord');

		assert.equal(url, expectedUrl, 'URL is correct');
	});

	test('buildURL for deleteRecord returns the correct URL', function(assert) {
	    const snapshot = {
	        adapterOptions: {
	            moduleName: 'change',
	            moduleId: '123'
	        }
	    };

	    const expectedUrl = 'http://example.com/changes/123/review/456';
	    const url = this.adapter.buildURL('change-review', '456', snapshot, 'deleteRecord');

	    assert.equal(url, expectedUrl, 'URL is correct');
	});
});

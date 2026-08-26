import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import window, { setupWindowMock } from 'ember-window-mock';
import BrowserUtils from 'freshservice/utils/browser-utils';

const mockUserAgent = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

module('Unit | Utility | browser-utils', function(hooks) {
	setupTest(hooks);
	setupWindowMock(hooks);

	test('getBrowserInfo() correctly identifies browser and version', function (assert) {
		window.navigator.userAgent = mockUserAgent;
		const browserInfo = BrowserUtils.getBrowserInfo();

		assert.strictEqual(browserInfo.name, 'Chrome', 'Correctly identifies browser as Chrome');
		assert.strictEqual(browserInfo.version, '124', 'Correctly identifies browser version as 124');
  });
});

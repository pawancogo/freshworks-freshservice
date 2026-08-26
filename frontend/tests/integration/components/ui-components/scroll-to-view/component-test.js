import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, triggerEvent, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { t, setupIntl } from 'ember-intl/test-support';
import ScrollButton from 'freshservice/tests/pages/components/ui-components/scroll-to-view';

module('Integration | Component | ui-components/scroll-to-view', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupIntl(hooks);

	test('it detects scroll position and handles button clicks for html Element', async function (assert) {
		document.documentElement.style.height = '2000px';

		await render(hbs`<UiComponents::ScrollToView />`);

		window.scrollTo(0, 0);
		await triggerEvent(window, 'scroll');
		assert.equal(
			ScrollButton.text,
			t('fs.common.scroll_down'),
			'Detected scrolling to the top of HTML Element'
		);

		window.scrollTo(0, document.documentElement.scrollHeight);
		await triggerEvent(window, 'scroll');

		await waitUntil(() => ScrollButton.text === t('fs.common.scroll_up'), {
			timeout: 2000,
		});
		assert.equal(
			ScrollButton.text,
			t('fs.common.scroll_up'),
			'Detected scrolling to the bottom of HTML Element'
		);
		await ScrollButton.click();
		await waitUntil(() => window.scrollY === 0, { timeout: 2000 });
		await triggerEvent(window, 'scroll');
		await waitUntil(() => ScrollButton.text === t('fs.common.scroll_down'), {
			timeout: 2000,
		});
		assert.equal(
			window.scrollY,
			0,
			'Window scrolled to top after button click'
		);
		assert.equal(
			ScrollButton.text,
			t('fs.common.scroll_down'),
			'Button text changed to scroll down after scrolling to top'
		);

		document.documentElement.style.height = '';
	});

	test('it detects scroll to the top and bottom for passed Element', async function (assert) {
		await render(hbs`
        <div class="test-element" style="height:600px;overflow:auto;">
            <div style="height:2000px">
                <UiComponents::ScrollToView @selector=".test-element"/>
            </div>
        </div>`
		);

		const element = document.querySelector('.test-element');

		element.scrollTo(0, 0);
		await triggerEvent(element, 'scroll');
		assert.equal(ScrollButton.text, t('fs.common.scroll_down'), 'Detected scrolling to the top of passed Element');

		element.scrollTo(0, element.scrollHeight);
		await triggerEvent(element, 'scroll');

		await waitUntil(() => ScrollButton.text === t('fs.common.scroll_up'), {timeout: 2000});
		assert.equal(ScrollButton.text, t('fs.common.scroll_up'), 'Detected scrolling to the bottom of passed Element');

		await ScrollButton.click();

		await waitUntil(() => ScrollButton.text === t('fs.common.scroll_down'), {timeout: 2000});

		assert.equal(element.scrollTop, 0, 'Scroll moved to top of the element');
		assert.equal(ScrollButton.text, t('fs.common.scroll_down'), 'After clicking on scroll up button, scroll should go to top');
	});
});

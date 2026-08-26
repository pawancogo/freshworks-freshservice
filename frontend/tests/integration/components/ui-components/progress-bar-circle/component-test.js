import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, triggerEvent, find, waitFor } from '@ember/test-helpers';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { hbs } from 'ember-cli-htmlbars';

module(
	'Integration | Component | ui-components/progress-bar-circle',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function() {
			this.set('wsLength', 2);
			this.set('wsTotal', 25);
			window.localStorage.removeItem('workspaceProgressBarCollapsed');
		});

		async function renderComponent() {
			await render(hbs`
				<UiComponents::ProgressBarCircle 
					@wsLength = {{this.wsLength}}
					@wsTotal = {{this.wsTotal}}
					@localStorageKey = "workspaceProgressBarCollapsed"
					@bannerText = {{t "fs.common.workspace_utilised" total=this.wsTotal}}
					@shrinkIcon = "shrink-bar"
				/>
			`);
		}

		test('it calculates the correct percentage', async function (assert) {
			await renderComponent();

			assert
				.dom('#progress-circle')
				.hasAttribute(
					'style',
					'--progress-value: 10; --progress-color: var(--color-fill-semantic-success-mild);',
					'The percentage is rounded to 10%.'
				);
		});

		test('it toggles the banner visibility', async function (assert) {
			await renderComponent();
			assert
				.dom('.progress-bar-circle-container .shrink-icon')
				.exists('The shrink icon is initially visible.');
			
			await click('.shrink-icon');
			await renderComponent();
			assert
				.dom('.progress-bar-circle-container .shrink-icon')
				.doesNotExist('The shrink icon is not visible after toggling.');
		});

		test('it toggles the collapsed state on mouseover', async function (assert) {
			window.localStorage.setItem('workspaceProgressBarCollapsed', true);
			await renderComponent();
			const progressBar = find('#progress-circle');
			await triggerEvent(progressBar, 'mouseover');
			await waitFor('.banner-content', { timeout: 300 });

			assert
				.dom('.progress-bar-circle-container')
				.hasClass('active', 'Banner is shown on hover when collapsed');
			
			await triggerEvent(progressBar, 'mouseout');

			assert
				.dom('.progress-bar-circle-container active')
				.doesNotExist('Banner is hidden on mouseout when collapsed');
		});

		test('it sets the correct banner text', async function (assert) {
			await renderComponent();

			assert
				.dom('[data-test-id="progress-bar-banner-text"]')
				.exists('The banner text is rendered correctly.');
		});
	}
);

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';

module(
	'Integration | Component | ui-components/loaders/badge',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);

		test('it renders with default values', async function (assert) {
			// Render the component with default values
			await render(hbs`<UiComponents::Loaders::Badge/>`);

			assert
				.dom('.loading-badge span')
				.hasText(this.intl.t('fs.common.loading'));
			assert
				.dom('.loading-badge-img')
				.hasAttribute('src', '/a/assets/images/ellipsis-loader.svg');
			assert
				.dom('.loading-badge-img')
				.hasAttribute('alt', this.intl.t('fs.common.loading'));
		});

		test('it renders with custom values', async function (assert) {
			this.set('message', 'Custom Loading Message');
			this.set('imageSrc', '/a/assets/inline-svg/app-common/ellipsis.svg');

			// Render the component with custom values
			await render(
				hbs`<UiComponents::Loaders::Badge
              @message={{this.message}} 
              @imageSource={{this.imageSrc}} />`
			);

			assert.dom('.loading-badge span').hasText('Custom Loading Message');
			assert
				.dom('.loading-badge-img')
				.hasAttribute('src', '/a/assets/inline-svg/app-common/ellipsis.svg');
		});
	}
);

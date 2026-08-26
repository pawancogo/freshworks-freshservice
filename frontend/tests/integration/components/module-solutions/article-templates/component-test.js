import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import ArticleTemplates from 'freshservice/tests/pages/components/module-solutions/article-templates';

module(
	'Integration | Component | module-solutions/article-templates',
	function (hooks) {
		setupRenderingTest(hooks);

		test('should render article templates list container', async function (assert) {
			await render(hbs`<ModuleSolutions::ArticleTemplates />`);

			assert.ok(
				ArticleTemplates.articleTemplatesList.exists,
				'should render article templates list container'
			);
		});

		test('should render react content wrapper for article templates', async function (assert) {
			await render(hbs`<ModuleSolutions::ArticleTemplates />`);

			assert.ok(
				ArticleTemplates.reactContentWrapper.exists,
				'should render react content wrapper for article templates'
			);
		});
	}
);

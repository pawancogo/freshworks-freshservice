import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | module-solutions/author-collaboration', function (hooks) {
	setupRenderingTest(hooks);

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::AuthorCollaboration
				@articleId={{this.articleId}}
			/>
		`);
	}

	test('it renders the component with RenderReactComponent', async function (assert) {
		this.set("articleId", "123");
		await renderComponent();

		assert.dom('#module-solutions-author-collaboration-template').exists('Component wrapper exists');
	});

	test('it renders with the correct article ID prop', async function (assert) {
		this.set("articleId", "456");
		await renderComponent();

		assert.dom('#module-solutions-author-collaboration-template').exists('Component renders with article ID');
	});
});

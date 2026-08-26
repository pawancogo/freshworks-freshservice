import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { t } from 'ember-intl/test-support';
import { create } from 'ember-cli-page-object';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import CODE_SNIPPET from 'freshservice/tests/pages/components/ui-components/code-snippet';

const snippet = create(CODE_SNIPPET);

async function renderComponent() {
	await render(hbs `<UiComponents::CodeSnippet 
		@snippet={{this.codeSnippet}}
		@titleKey={{this.titleKey}}
	/>`);
}

module('Integration | Component | ui-components/code-snippet', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
	
	hooks.beforeEach(async function() {
		setProperties(this, {
			codeSnippet: `<fs-st-badge badge-id="1" domain="ritikesh.freshservice.com"></fs-st-badge>`,
			titleKey: "fs.common.code_snippet"
		});
	});

  test('it renders', async function(assert) {
		await renderComponent();
		
		assert.equal(
			snippet.header.title,
			t('fs.common.code_snippet'),
			'Code snippet title is rendered'
		);
		assert.true(snippet.header.copyBtn.isVisible, 'Copy button is rendered');
		assert.true(snippet.body.isVisible, 'Code snippet body is rendered');
		assert.equal(snippet.body.text, this.codeSnippet, 'Code snippet is rendered');
		assert.dom(snippet.header.copyBtn.scope).hasAttribute('data-clipboard-text', this.codeSnippet);
  });
});

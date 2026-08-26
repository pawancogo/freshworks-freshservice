import { module, skip } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import Service from '@ember/service';
import { click } from '@ember/test-helpers';
import { dynamicImportMirror } from 'freshservice/utils/portal-designer';

const BUILDER_SERVICE_STUB = Service.extend({
  postDraft(){
    //do nothing
  }
})

const MODEL_MOCK = {
		content: {pages: {portal_home:"<div>Welcome Home</div>"}}
}

const PAGE = 'portal-home';

module('Integration | Component | portal-designer/code-editor', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function(){
		this.owner.register('service:portal-builder', BUILDER_SERVICE_STUB);
		this.set('model', MODEL_MOCK);
		this.set('page', PAGE);
		await dynamicImportMirror();
	})

  skip('it renders', async function(assert) {
    await render(hbs`<PortalDesigner::CodeEditor @model={{this.model}} @page={{this.page}} />`);

		assert.equal(this.element.getElementsByClassName('CodeMirror').length, 1, 'codemirror initiated');

		assert.equal(this.element.getElementsByClassName('CodeMirror')[0].getElementsByClassName('CodeMirror-line')[0].innerText, "<div>Welcome Home</div>", 'Editor value exists');

		await click('[data-test-id="toggle-placeholder"]');

		assert.ok(this.element.querySelector('[data-test-id="toggle-placeholder"].active'), 'toggle placeholder active');

		assert.ok(this.element.querySelector('.editor-placeholder-content'), 'placeholder modal opened');

		assert.equal(this.element.querySelectorAll('[data-test-id="placeholder-category"]').length, 4, 'only available placeholder categories are displayed'); //?since we are loading "portal-home" page here, available placeholder categories should be 4.

		await click('[data-test-id="toggle-fullscreen"]');

		assert.ok(this.element.querySelector('[data-test-id="toggle-fullscreen"].active'), 'toggle fullscreen button active');

		assert.ok(this.element.querySelector('.CodeMirror.CodeMirror-fullscreen'), 'fullscreen toggled');

    assert.ok(true);
  });
});

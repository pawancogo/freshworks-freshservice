import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

module('Integration | Component | portal-designer/placeholder-modal/header', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function(){
		this.set('onCloseModal', ()=>{});
	})

  test('it renders with close button', async function(assert) {

    await render(hbs`<PortalDesigner::PlaceholderModal::Header
			@title       = {{t "portal_designer.placeholder_modal_title"}}
			@closeAction = {{this.onCloseModal}}
		/>`);

		assert.equal(this.element.querySelector('[data-test-id="placeholder-modal-title"]').innerText, this.intl.t('portal_designer.placeholder_modal_title'), 'placeholder modal title renders correctly');

		assert.ok(this.element.querySelector('[data-test-placeholders="close"]'), 'close button exists');
  });

	test('it renders without close button', async function(assert) {

    await render(hbs`<PortalDesigner::PlaceholderModal::Header
			@title       = {{t "portal_designer.placeholder_modal_title"}}
		/>`);

		assert.notOk(this.element.querySelector('[data-test-placeholders="close"]'), 'close button does not exists');
  });
});

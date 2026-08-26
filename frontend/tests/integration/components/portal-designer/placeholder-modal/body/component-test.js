import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import PLACEHOLDERS_LIST from 'freshservice/constants/portal-designer/designer-placeholders';

const EMPTY_PLACEHOLDERS_LIST = [{category:'test', placeholders:[]}];

module('Integration | Component | portal-designer/placeholder-modal/body', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function(){
		this.set('onPlaceholderClick', ()=>{}); //do nothing
		this.set('placeholdersData', PLACEHOLDERS_LIST(this.intl))
	})
  test('it renders', async function(assert) {

    await render(hbs`<PortalDesigner::PlaceholderModal::Body
		@secondaryText          = {{t "portal_designer.placeholder_modal_intro_text"}}
    @placeholdersData       = {{ this.placeholdersData }}
    @placeholderClickAction =  {{this.onPlaceholderClick}}
		/>`);

		assert.equal(this.element.querySelectorAll('[data-test-id="placeholder-category"]').length, 2, 'placeholders category is correctly rendered');

		assert.ok(this.element.querySelector('[data-test-placeholders="placeholder"]'), 'placeholder buttons rendered');

		this.set('placeholdersData', EMPTY_PLACEHOLDERS_LIST);

		assert.ok(this.element.querySelector('[data-test-placeholders="notAvailable"]'), 'no placeholders available');
  });


});

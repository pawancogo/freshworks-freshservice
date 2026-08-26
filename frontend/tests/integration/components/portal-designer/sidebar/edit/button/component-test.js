import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render , click} from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

const MOCK_SELECTION_DATA = { 
	styleData: { marginTop: '0px' },
	elementProperties: { 
		customButtonProperties: { 
			marginTop: '10px',
			fontSize: '12px' 
		},
		childIds: ['inp'] 
	}
};
const MOCK_SELECTION_STYLE =  {
	alignment: '',
	background: ''
}

module('Integration | Component | portal-designer/sidebar/edit/button', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.server.loadFixtures('languages');
		this.builder = this.owner.lookup('service:portal-builder');
		this.builder.selection.data = MOCK_SELECTION_DATA;
		this.builder.sendToPortal = function () {
			//do nothing
		}
		this.builder.updateStyle = function () {
			//do nothing
		}
		this.builder.onPropertyChange = function () {
			// do nothing
		}
		this.set('selectionStyle',MOCK_SELECTION_STYLE)
	})

	test('it renders text-buttons', async function (assert) {

		await render(hbs`
		<div id="editor-component-label"></div>
    	<PortalDesigner::Sidebar::Edit::Button
      	@selectionStyle = {{this.selectionStyle}}
    	/>`);
		assert.ok(true);
		assert.dom('.link-button').exists();
		assert.dom('.link-button').hasText('t:portal_designer.new_section:()');
		assert.dom('.manage-translations').exists();
		assert.dom('.manage-translations').hasText('t:portal_designer.manage_translations:()')
	});

	test('it renders text-buttons and triggers click event', async function (assert) {
		this.builder.sendToPortal = function (params) {
			assert.equal(params.type, 'selectSection')
		}
		await render(hbs`
		<div id="editor-component-label"></div>
    	<PortalDesigner::Sidebar::Edit::Button
      	@selectionStyle = {{this.selectionStyle}}
    	/>`);
		assert.dom('.link-button').exists();
		click('.link-button');
	});

});

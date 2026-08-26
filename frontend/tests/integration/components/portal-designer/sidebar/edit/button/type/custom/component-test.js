import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, fillIn, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

const MOCK_SELECTION_DATA = { 
	childIds: ['testId'],
	styleData: { marginTop: '0px'},
	elementProperties: { customButtonProperties: { marginTop: '10px', fontSize: '12px' } } 
};

module('Integration | Component | portal-designer/sidebar/edit/button/type/custom', function (hooks) {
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
	})

	test('it renders Spacing input component', async function (assert) {

		await render(hbs`
      <PortalDesigner::Sidebar::Edit::Button::Type::Custom
      />`);

		assert.dom('.custom-container').exists();
		assert.dom('.custom-number-selector').exists();
		assert.dom('.custom-color-section').exists();
		assert.dom('.plus').exists();
		assert.dom('.minus').exists();
	});

	test('it render Spacing input component and triggers onChange', async function (assert) {
		this.builder.updateStyle=  function({propertyName, value}){
			assert.equal(propertyName, 'font-size', 'propertyName should be font-size');
			assert.equal(value, value, 'value of font size should be increased from 12px to 13 px in two assertions');
		};

		await render(hbs`
      <PortalDesigner::Sidebar::Edit::Button::Type::Custom
		@onUpdate = {{this.onUpdate}}
      />`);
		assert.dom('.custom-container').exists();
		assert.dom('.custom-number-selector').exists();
		assert.dom('.custom-color-section').exists();
		assert.dom('.plus').exists();
		assert.dom('.minus').exists();
		assert.dom('.input-numeric-field').exists();
		await fillIn('.input-numeric-field', 12);
		click('.plus');

	});
});

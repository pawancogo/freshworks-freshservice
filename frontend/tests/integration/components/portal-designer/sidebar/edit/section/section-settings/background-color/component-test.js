import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, fillIn } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import sinon from 'sinon';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';



const MOCK_SELECTION_DATA = { styleData: { backgroundColor: 'rgb(180, 75, 75)' }, id: 'testId' };

const MOCK_ARGS = {template: 'home', propertyName: 'background-color', value:'#ff0000', elementId: MOCK_SELECTION_DATA.id}

module('Integration | Component | portal-designer/sidebar/edit/section/section-settings/background-color', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
    this.builder = this.owner.lookup('service:portal-builder');
    this.builder.selection.data = MOCK_SELECTION_DATA;
  })

  test('should render the color text', async function(assert) {

    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundColor />
    `);

    assert.dom('[data-test-id="color-value"]').hasText('#b44b4b');
  });

  test('should update the color value on input', async function(assert) {
    assert.expect(4);
    this.builder.sendToPortal = function({type, propertyName, value}){
      assert.equal(type, 'styleUpdate', 'Type argument is correct');
      assert.equal(propertyName, 'backgroundColor', 'Property name argument is correct');
      assert.equal(value, '#ff0000', 'Value argument is correct');
    };

    this.builder.updateStyle = function(){
      // do nothing
    }

    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundColor />
    `);
    const colorInputWrapper = this.element.querySelector('[data-test-id="color-input-wrapper"]');
    const colorInput = colorInputWrapper.querySelector('input');
    await fillIn(colorInput, MOCK_ARGS.value);
    assert.equal(this.builder.selection.data.styleData.backgroundColor, MOCK_ARGS.value, 'Color value is updated correctly');
  });

  test('should trigger the updateStyle method on color change', async function(assert) {
    this.builder.sendToPortal = function(){
      //do nothing
    };

    const updateStyleSpy = sinon.spy();
    this.builder.updateStyle = updateStyleSpy;

    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Section::SectionSettings::BackgroundColor />
    `);

    const colorInputWrapper = this.element.querySelector('[data-test-id="color-input-wrapper"]');
    const colorInput = colorInputWrapper.querySelector('input');
    await fillIn(colorInput, MOCK_ARGS.value);
    assert.ok(updateStyleSpy.withArgs(MOCK_ARGS).calledOnce, 'template, peropertyName and colorInput value should be similar to input value');
    assert.equal(this.builder.selection.data.styleData.backgroundColor, MOCK_ARGS.value, 'Color value is updated correctly');
  });
});


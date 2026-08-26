import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, fillIn, triggerEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';


const MOCK_VALUE = 5;
const MOCK_ARGS = {
  template: undefined,
  elementId: 'test' ,
  propertyName: 'margin-top',
  value: MOCK_VALUE + 'px'
};

const MOCK_SELECTION_DATA =  { styleData: { marginTop: '0px' }, id: 'test' };

module('Integration | Component | portal-designer/sidebar/edit/spacing/spacing-input', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
	setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    this.server.loadFixtures('languages');
	  this.builder = this.owner.lookup('service:portal-builder');
    this.builder.selection.data = MOCK_SELECTION_DATA;
    this.builder.sendToPortal = function(){
        //do nothing
      }
	  this.builder.updateStyle = function(){
		    //do nothing
	    }
    });

  test('it renders Spacing input component', async function(assert) {
  
    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Spacing::SpacingInput
	  	@side="top"
	  	@spacingType='margin'
      />`);

	assert.dom('.spacing-side').exists();
	assert.dom('#spacing-input-top').exists();
  });

  test('it render Spacing input component and triggers onChange', async function(assert) {

    const updateStyleSpy = sinon.spy();
    this.builder.updateStyle = updateStyleSpy;
    
    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Spacing::SpacingInput
	  	@side="top"
	  	@spacingType='margin'
      />`);

    assert.dom('.spacing-side').exists();
    assert.dom('#spacing-input-top').exists();
    await fillIn('#spacing-input-top', MOCK_VALUE);
    assert.ok(updateStyleSpy.withArgs(MOCK_ARGS).calledOnce,'send to portal called once with args');
  });

  test('it does not prevents default for valid keypresses', async function(assert) {
  
    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Spacing::SpacingInput
	  	@side="top"
	  	@spacingType='margin'
      />`);

  const event = new KeyboardEvent('keypress', { key: '5' });
  await triggerEvent('#spacing-input-top', 'keypress', event);
  assert.notOk(event.defaultPrevented, 'The keypress event should not have been prevented');
  });

  test('it prevents default for invalid keypresses', async function(assert) {
    await render(hbs`
      <PortalDesigner::Sidebar::Edit::Spacing::SpacingInput
        @side="top"
        @spacingType='margin'
      />
    `);
    const event = new KeyboardEvent('keypress', { key: 'a' });
    await triggerEvent('#spacing-input-top', 'keypress', {key: 'a'});
    assert.notOk(event.defaultPrevented, 'The keypress event should have been prevented');
  });
  
});

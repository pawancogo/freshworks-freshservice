import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import sinon from "sinon";


module('Integration | Component | portal-designer/sidebar/edit/header/toggle-element', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);


  test('updating text triggers appropriate actions', async function(assert) {

    this.set('companyNameIsChecked', true);
    this.set('companyName', 'Test Company');
	const spy = sinon.spy();
    this.set('onClick', spy);

    await render(hbs`
    	<PortalDesigner::Sidebar::Edit::Header::ToggleElement
			@labelText              = "company_name"
			@className              = "portal-logo"
			@checked                = {{this.companyNameIsChecked}}
			@onClick                = {{this.onClick}}
			@enableTextInput        = {{true}}
			@inputValue             = {{this.companyName}}
		/>
    `);

    assert.dom('.toggle-element').exists();
	assert.dom('.portal-logo').exists();
	assert.dom('.portal-logo').hasAttribute('aria-pressed', 'true');
    assert.dom('.toggle-element').hasText('t:portal_designer.company_name:()');
	await click('.portal-logo');
	assert.ok(
		spy.calledOnce,
		"portal logo update button was called once as expected"
	)
  });
});

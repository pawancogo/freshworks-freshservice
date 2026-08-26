import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import REOPEN_INTERVAL_PAGE from 'freshservice/tests/pages/components/admin/itom/alert-integrations/integrations/advanced-settings/reopen-interval';
import formUtils from 'freshservice/tests/pages/components/utils/form-fields';

module('Integration | Component | admin | itom | alert-integrations | integrations | advanced-settings | reopen-interval', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);


  hooks.beforeEach( async function () {
		this.store = this.owner.lookup('service:store');
		const record = this.server.create('integration');
    stubCurrentAccount();
		const stub = sinon.stub();
		const integration = await this.store.findRecord('integration', record.id);
    this.setProperties({
      advancedSettings: integration.advanced_settings,
      updateReopenInterval: stub,
    });
	});

  hooks.afterEach(function(){
    this.owner.destroy('service:store');
  })

  test('should handle the input changes properly', async function(assert) {

    await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::EditMonitoringTool::AdvancedSettings::ReopenInterval
				@advancedSettingsData		=	{{this.advancedSettings}}
				@updateReopenInterval 	= {{this.updateReopenInterval}}
				@hideLabel							= {{true}}
			/>`);

    assert.ok(REOPEN_INTERVAL_PAGE.reOpenIntervalDropdown.isPresent);

    await REOPEN_INTERVAL_PAGE.fillReOpenInterval('100');
    assert.equal(REOPEN_INTERVAL_PAGE.errorMsg.text, 'This field must be less than or equal to 60','Error msg is displayed properly for maximum value of minutes');
    await REOPEN_INTERVAL_PAGE.fillReOpenInterval('-1');
    assert.equal(REOPEN_INTERVAL_PAGE.errorMsg.text, 'This field must be greater than or equal to 0','Error msg is displayed properly for minimum value of minutes');
    await REOPEN_INTERVAL_PAGE.reOpenIntervalDropdown.click();
    await formUtils.selectSingleByClassName('.re-open-interval-choice', 1);

    assert.equal(REOPEN_INTERVAL_PAGE.errorMsg.text, 'This field must be greater than or equal to 2', 'Error msg is displayed properly if user changes the dropdown to hours from minutes');
  });

  test('should map the data properly if reopen interval is more than 60 min', async function(assert) {
    const record = this.server.create('integration', 'withHourlyReopenInterval');
    const integration = await this.store.findRecord('integration', record.id);
    this.setProperties({
      advancedSettings: integration.advanced_settings,
    });
    await render(hbs`<Admin::Itom::AlertIntegrations::Integrations::EditMonitoringTool::AdvancedSettings::ReopenInterval
      @advancedSettingsData		=	{{this.advancedSettings}}
      @updateReopenInterval 	= {{this.updateReopenInterval}}
      @hideLabel							= {{true}}
    />`);

    assert.ok(REOPEN_INTERVAL_PAGE.reOpenIntervalDropdown.isPresent);
    await REOPEN_INTERVAL_PAGE.fillReOpenInterval('31');
    assert.equal(REOPEN_INTERVAL_PAGE.errorMsg.text, 'This field must be less than or equal to 24', 'Error msg is displayed properly for maximum value of hours');

    await REOPEN_INTERVAL_PAGE.fillReOpenInterval('1');
    assert.equal(REOPEN_INTERVAL_PAGE.errorMsg.text, 'This field must be greater than or equal to 2', 'Error msg is displayed properly for minimum value of hours');

    await REOPEN_INTERVAL_PAGE.reOpenIntervalDropdown.click();
    await formUtils.selectSingleByClassName('.re-open-interval-choice', 0);
    assert.equal(REOPEN_INTERVAL_PAGE.errorMsg.text, '',  'Error msg should not display if user changes the dropdown to minutes from hours');
  });
});

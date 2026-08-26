import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | ui-components/dropdown/license', function(hooks) {
  
	setupRenderingTest(hooks);
	setupTranslations(hooks);

  hooks.beforeEach(async function(assert){

    this.onChangeSelect = () => {
      assert.ok('change action called');
    }
  });


  test('should list the license options with available text', async function(assert) {
    this.agentLicenseOptions = [
      {
        id: 'business_fulltime',
        disabled: true,
        display_name: 'Business Full-Time',
        available_license_text: 'No additional seat available'
      },
      {
        id: 'it_fulltime',
        disabled: false,
        display_name: 'IT Full-Time',
        available_license_text: '10 additional seats available'
      },
      {
        id: 'it_occasional',
        disabled: false,
        display_name: 'IT Occasional',
        available_license_text: '1 additional daypass available'
      }
    ];

    this.selectedOption = this.agentLicenseOptions[1]; // it_fulltime selected.
    await render(hbs`<PowerSelect
      @classNames="license-dropdown"
      @options={{this.agentLicenseOptions}} 
      @optionsComponent="ui-components/dropdown/license"
      @selected={{this.selectedOption}}
      @onchange={{this.onChangeSelect}} 
      @searchEnabled={{false}}
      @renderInPlace={{true}} as |choice|>
      {{choice.display_name}}
    </PowerSelect>`);

    await clickTrigger('.license-dropdown');

    this.agentLicenseOptions.forEach(licenseOption => {
      let option = assert.dom(`[data-test-id="license-option-${licenseOption.id}"]`);
      let optionLicenseTextDiv = assert.dom(`[data-test-id="license-option-${licenseOption.id}"] .available-license-text`);
      
      optionLicenseTextDiv.hasText(licenseOption.available_license_text);
      option.hasAttribute('aria-selected', `${licenseOption.id === this.selectedOption.id}`);

      if(licenseOption.disabled) {
        option.hasAttribute('aria-disabled', 'true');
      } else {
        option.doesNotHaveAttribute('aria-disabled');
      }
      
    });

    await FormFields.selectSingleByClassName('.license-dropdown', 2);  // it_occasional selected.
    await clickTrigger('.license-dropdown');

    assert.dom(`[data-test-id="license-option-it_occasional"]`).hasAttribute('aria-selected', 'false');
    assert.dom(`[data-test-id="license-option-it_fulltime"]`).hasAttribute('aria-selected', 'true');

  });

  test('should list the license options with default available license text', async function(assert) {
    this.softwareLicenseOptions = [
      {
        id: '1',
        display_name: 'Limited license',
        available_license_count: 10
      },
      {
        id: '2',
        display_name: 'Unlimited license',
        available_license_count: null
      }
    ]

    this.selectedOption = this.softwareLicenseOptions[1]; // it_fulltime selected.
    await render(hbs`<PowerSelect
      @classNames="license-dropdown"
      @options={{this.softwareLicenseOptions}} 
      @optionsComponent="ui-components/dropdown/license"
      @selected={{this.selectedOption}}
      @onchange={{this.onChangeSelect}} 
      @searchEnabled={{false}}
      @renderInPlace={{true}} as |choice|>
      {{choice.display_name}}
    </PowerSelect>`);

    await clickTrigger('.license-dropdown');

    this.softwareLicenseOptions.forEach(licenseOption => {
      let option = assert.dom(`[data-test-id="license-option-${licenseOption.id}"]`);
      let optionLicenseTextDiv = assert.dom(`[data-test-id="license-option-${licenseOption.id}"] .available-license-text`);
      
      if(licenseOption.available_license_count === null) {
        optionLicenseTextDiv.hasText(`${this.intl.t('fs.common.placeholders.available_license')} : ${this.intl.t('fs.applications.detail.visuals.unlimited')}`);
      } else {
        optionLicenseTextDiv.hasText(`${this.intl.t('fs.common.placeholders.available_license')} : ${licenseOption.available_license_count}`);
      }
      option.hasAttribute('aria-selected', `${licenseOption.id === this.selectedOption.id}`);
      
    });


  });
});

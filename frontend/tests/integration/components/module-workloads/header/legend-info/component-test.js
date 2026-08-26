import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | module-workloads/header/legend-info', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		let settings = {
			"low_workload": {
					"inclusive": "false",
					"percentage": 80
			},
			"high_workload": {
					"inclusive": "true",
					"percentage": 100
			}
		}
		this.set('settings', settings);
	});

	test('it should render the legend-info dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::Header::LegendInfo
			@settings = {{this.settings}}/>`);
		assert.dom('[data-test-id="wlm-capacity-header-legend-info-dd-trigger"]').exists();
  });

	test('it should render threshold info in the dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::Header::LegendInfo
			@settings = {{this.settings}}/>`);
		await click('[data-test-id="wlm-capacity-header-legend-info-dd-trigger"]');
		assert.dom('[data-test-id="wlm-legend-info-threshold-under"]').exists();
		assert.dom('[data-test-id="wlm-legend-info-threshold-optimally"]').exists();
		assert.dom('[data-test-id="wlm-legend-info-threshold-over"]').exists();
		assert.dom('[data-test-id="wlm-legend-info-threshold-not"]').exists();
  });

	test('it should render low workload threshhold in dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::Header::LegendInfo
      @settings = {{this.settings}}/>`);
		await click('[data-test-id="wlm-capacity-header-legend-info-dd-trigger"]');
		let infoElem = this.element.querySelector('[data-test-id="wlm-legend-info-threshold-under"]');

		let label = infoElem.querySelector('.wlm-legend-label').textContent.trim()
		assert.equal(label, this.intl.t('fs.workload.cell.threshold_type.under_allocated'));
  });

	test('it should render optimally workload threshhold in dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::Header::LegendInfo
      @settings = {{this.settings}}/>`);
		await click('[data-test-id="wlm-capacity-header-legend-info-dd-trigger"]');
		let infoElem = this.element.querySelector('[data-test-id="wlm-legend-info-threshold-optimally"]');

		let label = infoElem.querySelector('.wlm-legend-label').textContent.trim()
		assert.equal(label, this.intl.t('fs.workload.cell.threshold_type.optimally_allocated'));
  });

	test('it should render over allocated threshhold in dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::Header::LegendInfo
			@settings = {{this.settings}}/>`);
		await click('[data-test-id="wlm-capacity-header-legend-info-dd-trigger"]');
		let infoElem = this.element.querySelector('[data-test-id="wlm-legend-info-threshold-over"]');

		let label = infoElem.querySelector('.wlm-legend-label').textContent.trim()
		assert.equal(label, this.intl.t('fs.workload.cell.threshold_type.over_allocated'));
  });

	test('it should render not allocated threshhold in dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::Header::LegendInfo
			@settings = {{this.settings}}/>`);
		await click('[data-test-id="wlm-capacity-header-legend-info-dd-trigger"]');
		let infoElem = this.element.querySelector('[data-test-id="wlm-legend-info-threshold-not"]');

		let label = infoElem.querySelector('.wlm-legend-label').textContent.trim()
		assert.equal(label, this.intl.t('fs.workload.cell.threshold_type.not_allocated'));
		let threshholdValue = infoElem.querySelector('.wlm-legend-threshold').textContent.trim()
		assert.equal(threshholdValue, '(=0%)');
  });

	test('it should render status-category info in the dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::Header::LegendInfo
			@settings = {{this.settings}}/>`);
		await click('[data-test-id="wlm-capacity-header-legend-info-dd-trigger"]');
		assert.dom('[data-test-id="wlm-legend-info-status-open"]').exists();
		assert.dom('[data-test-id="wlm-legend-info-status-in_progress"]').exists();
		assert.dom('[data-test-id="wlm-legend-info-status-done"]').exists();
		assert.dom('[data-test-id="wlm-legend-info-status-delayed"]').exists();
  });

	test('it should render open status legend info in dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::Header::LegendInfo
			@settings = {{this.settings}}/>`);
		await click('[data-test-id="wlm-capacity-header-legend-info-dd-trigger"]');
		let infoElem = this.element.querySelector('[data-test-id="wlm-legend-info-status-open"]');
		let label = infoElem.querySelector('.wlm-legend-label').textContent.trim()
		assert.equal(label, this.intl.t('fs.common.open'));
  });

	test('it should render in progress status legend info in dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::Header::LegendInfo
			@settings = {{this.settings}}/>`);
		await click('[data-test-id="wlm-capacity-header-legend-info-dd-trigger"]');
		let infoElem = this.element.querySelector('[data-test-id="wlm-legend-info-status-in_progress"]');
		let label = infoElem.querySelector('.wlm-legend-label').textContent.trim()
		assert.equal(label, this.intl.t('fs.common.in-progress'));
  });

	test('it should render done status legend info in dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::Header::LegendInfo
			@settings = {{this.settings}}/>`);
		await click('[data-test-id="wlm-capacity-header-legend-info-dd-trigger"]');
		let infoElem = this.element.querySelector('[data-test-id="wlm-legend-info-status-done"]');
		let label = infoElem.querySelector('.wlm-legend-label').textContent.trim()
		assert.equal(label, this.intl.t('fs.common.done'));

  });

	test('it should render done status legend info in dropdown', async function(assert) {
    await render(hbs`<ModuleWorkloads::Header::LegendInfo
			@settings = {{this.settings}}/>`);
		await click('[data-test-id="wlm-capacity-header-legend-info-dd-trigger"]');
		let infoElem = this.element.querySelector('[data-test-id="wlm-legend-info-status-delayed"]');
		let label = infoElem.querySelector('.wlm-legend-label').textContent.trim()
		assert.equal(label, this.intl.t('fs.workload.gantt.status_category.delayed'));
  });
});

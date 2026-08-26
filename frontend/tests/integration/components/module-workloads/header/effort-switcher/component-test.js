import Workload from 'freshservice/tests/pages/components/module-workloads/workload';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | module-workloads/header/effort-switcher', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.set('setEffortView', () => { });
	})
	test('it should render the effort switcher dropdown', async function (assert) {
		await render(hbs`<ModuleWorkloads::Header::EffortSwitcher />`);
		assert.ok(Workload.effortSwitcherTriggerPresence, 'Effort switcher trigger is rendered');
	});

	test('it should render default to hour effort', async function (assert) {
		await render(hbs`<ModuleWorkloads::Header::EffortSwitcher @effortView="hour" />`);
		assert.equal(Workload.effortSwitcherSelection, this.intl.t('fs.workload.headers.effort.hour'))
	});

	test('it should render as given currentView', async function (assert) {
		await render(hbs`<ModuleWorkloads::Header::EffortSwitcher @effortView ='percent'/>`);
		assert.equal(Workload.effortSwitcherSelection, this.intl.t('fs.workload.headers.effort.percent'))
	});

	test('it should all the available view in the dropdown', async function (assert) {
		await render(hbs`<ModuleWorkloads::Header::EffortSwitcher/>`);
		await Workload.effortSwitcherTrigger();
		assert.ok(Workload.effortSwitcherHourOption, 'Hour option exists');
		assert.ok(Workload.effortSwitcherPercentOption, 'Percent option exists');
		assert.ok(Workload.itemAssignedPresence, 'Item Assigned is present');
	});

	test('it should call the changeEffortView with percent selection', async function (assert) {
		this.set('currentEffort', 'hour')
		this.set('changeEffort', (value) => {
			assert.equal(value, 'percent')
			this.set('currentEffort', value);
		})
		await render(hbs`<ModuleWorkloads::Header::EffortSwitcher @setEffortView={{this.setEffortView}}  @effortView ="hour" @changeEffortView={{this.changeEffort}}/>`);
		assert.equal(Workload.effortSwitcherSelection, this.intl.t('fs.workload.headers.effort.hour'));
		await Workload.effortSwitcherTrigger();
		// item assigned options
		await Workload.effortSwitcherPercentOptionTrigger();
	});

	test('it should call the changeEffortView with item_assigned selection', async function (assert) {
		this.set('currentEffort', 'hour')
		this.set('changeEffort', (value) => {
			assert.equal(value, 'item_assigned')
			this.set('currentEffort', value);
		})
		await render(hbs`<ModuleWorkloads::Header::EffortSwitcher @currentView = {{this.currentEffort}} @setEffortView={{this.setEffortView}} @changeEffortView={{this.changeEffort}}/>`);
		await Workload.effortSwitcherTrigger();
		// item assigned options
		await Workload.itemAssignedTrigger();
		await Workload.effortSwitcherTrigger();
		assert.ok(Workload.itemAssignedPresence, 'Item assigned is rendered');
	});

});

import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import Service from "@ember/service";
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | module-workloads/manage-assignment-slider/assignment-overview', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function (){
		this.server.loadFixtures('users');
	});

	test('it should render the component', async function(assert) {
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::AssignmentOverview @userId="12"/>`);
		assert.dom('[data-test-id="wlm-mas-overview"]').exists()
  });

	test('it should render info of type of work item listed', async function(assert) {
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::AssignmentOverview @userId="12"/>`);
		let ele = this.element.querySelector('[data-test-id="wlm-mas-overview-hint"]');
		assert.equal(ele.textContent.trim(), this.intl.t('fs.workload.assignment.hint'))
  });

	test('it should render whos assignment', async function(assert) {
		this.set('selectedUser', {name:'sam'});
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::AssignmentOverview @selectedUser={{this.selectedUser}} @userId="12"/>`);
		let ele = this.element.querySelector('[data-test-id="wlm-mas-overview-who"]');
		assert.equal(ele.textContent.trim(), this.intl.t('fs.workload.assignment.manage.agent', {"agentName":"sam"})+' '+this.intl.t('fs.workload.assignment.manage.work'))
  });

	test('it should render user assignment meta', async function(assert) {
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::AssignmentOverview @userId="12"/>`);

		let totalAssignmentEle = this.element.querySelector('[data-test-id="wlm-mas-overview-meta-total"]');
		assert.equal(totalAssignmentEle.textContent.trim(), this.intl.t('fs.common.count_in_total', {"count":40}), 'Show total assignment');

		let unplannedAssignmentEle = this.element.querySelector('[data-test-id="wlm-mas-overview-meta-unplanned"]');
		assert.equal(unplannedAssignmentEle.textContent.trim(), `10 ${this.intl.t('fs.workload.assignment.unplanned')}`, 'Show unplanned assignment');

		let overdueAssignmentEle = this.element.querySelector('[data-test-id="wlm-mas-overview-meta-overdue"]');
		assert.equal(overdueAssignmentEle.textContent.trim(), `10 ${this.intl.t('fs.common.delayed')}`, 'Show delayed assignment');
  });

	test('it should render with default assignment if assignment metrics return with error', async function(assert) {
		this.owner.register('service:workload', Service.extend({
			getAssignmentsMetrics() {
				throw new Error('Throwing error in mock service')
			}
		}));
    await render(hbs`<ModuleWorkloads::ManageAssignmentSlider::AssignmentOverview @userId="12"/>`);

		let totalAssignmentEle = this.element.querySelector('[data-test-id="wlm-mas-overview-meta-total"]');
		assert.equal(totalAssignmentEle.textContent.trim(), this.intl.t('fs.common.count_in_total', {"count":0}), 'Show default total assignment');

		let unplannedAssignmentEle = this.element.querySelector('[data-test-id="wlm-mas-overview-meta-unplanned"]');
		assert.equal(unplannedAssignmentEle.textContent.trim(), `0 ${this.intl.t('fs.workload.assignment.unplanned')}`, 'Show default unplanned assignment');

		let overdueAssignmentEle = this.element.querySelector('[data-test-id="wlm-mas-overview-meta-overdue"]');
		assert.equal(overdueAssignmentEle.textContent.trim(), `0 ${this.intl.t('fs.common.delayed')}`, 'Show default delayed assignment');
  });
});

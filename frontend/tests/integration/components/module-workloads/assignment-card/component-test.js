import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import moment from 'moment';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setLocaleAndTimeZoneForMoment } from "freshservice/tests/lib/set-locale-timezone-moment";
import WorkloadAssignment from 'freshservice/Class/WorkloadAssignment';

module('Integration | Component | module-workloads/assignment-card', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
	setLocaleAndTimeZoneForMoment(hooks);

	hooks.beforeEach(function() {
		this.set('assignment', new WorkloadAssignment({
			id: '123',
			entityName: 'ticket',
			humanDisplayId: 'INC-123',
			title: 'This is test incident ticket',
			plannedStartDate: '2021-08-28T13:53:38+05:30',
			plannedEndDate: '2021-08-29T13:53:38+05:30',
			plannedEffort: '1h',
		}));
	});

  test('it should render the card', async function(assert) {
    await render(hbs`<ModuleWorkloads::AssignmentCard
			@showPlanningAttributes = {{true}}
			@assignment={{this.assignment}}/>`);
		assert.dom('[data-test-id="wlm-manage-assignment-card-123"]').exists();
  });

	test('it should render the humanDisplayId of the assignment', async function(assert) {
    await render(hbs`<ModuleWorkloads::AssignmentCard
			@showPlanningAttributes = {{true}}
			@assignment={{this.assignment}}/>`);
		let displayIdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-display-id-123"]')
		assert.equal(displayIdEle.textContent.trim(), '#INC-123');
  });

	test('it should render the title of the assignment', async function(assert) {
    await render(hbs`<ModuleWorkloads::AssignmentCard
			@showPlanningAttributes = {{true}}
			@assignment={{this.assignment}}/>`);
		let titleEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-title-123"]')
		assert.equal(titleEle.textContent.trim(), 'This is test incident ticket');
  });

	test('it should render the planned start date of the assignment', async function(assert) {
    await render(hbs`<ModuleWorkloads::AssignmentCard
			@showPlanningAttributes = {{true}}
			@assignment={{this.assignment}}/>`);
		let psdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-psd-123"]');
		assert.equal(psdEle.textContent.trim(), moment(this.assignment.plannedStartDate).format('DD MMM, YYYY hh:mm A'));
  });

	test('it should render the planned end date of the assignment', async function(assert) {
    await render(hbs`<ModuleWorkloads::AssignmentCard
			@showPlanningAttributes = {{true}}
			@assignment={{this.assignment}}/>`);
		let pedEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-ped-123"]');
		assert.equal(pedEle.textContent.trim(), moment(this.assignment.plannedEndDate).format('DD MMM, YYYY hh:mm A'));
  });

	test('it should render the planned effort of the assignment', async function(assert) {
    await render(hbs`<ModuleWorkloads::AssignmentCard
			@showPlanningAttributes = {{true}}
			@assignment={{this.assignment}}/>`);
		let psEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-pe-123"]')
		assert.equal(psEle.textContent.trim(), `${this.intl.t('fs.workload.assignment.property.planned_effort')}: 1h`);
  });

	test('it should render the planned start date, end date and effort of the assignment to not set if not defined', async function(assert) {
		this.set('unplannedAssignment', new WorkloadAssignment({
			id: '1234',
			entityName: 'ticket',
			humanDisplayId: 'INC-1234',
			title: 'Ticket does not have workload properties defined'
		}))
    await render(hbs`<ModuleWorkloads::AssignmentCard
			@showPlanningAttributes = {{true}}
			@assignment={{this.unplannedAssignment}}/>`);

		let displayIdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-display-id-1234"]')
		assert.equal(displayIdEle.textContent.trim(), '#INC-1234');
		let titleEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-title-1234"]')
		assert.equal(titleEle.textContent.trim(), 'Ticket does not have workload properties defined');
		let psdEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-psd-1234"]')
		assert.equal(psdEle.textContent.trim(), `${this.intl.t('fs.common.planned_start_date')} ${this.intl.t('fs.common.not_set')}`);
		let pedEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-ped-1234"]')
		assert.equal(pedEle.textContent.trim(), `${this.intl.t('fs.common.planned_end_date')} ${this.intl.t('fs.common.not_set')}`);
		let psEle = this.element.querySelector('[data-test-id="wlm-manage-assignment-card-pe-1234"]')
		assert.equal(psEle.textContent.trim(), `${this.intl.t('fs.workload.assignment.property.planned_effort')} ${this.intl.t('fs.common.not_set')}`);
  });

});

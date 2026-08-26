import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Integration | Component | admin/work-schedules/schedule-list', function (hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
      subscription: {
        subscription_plan: 'Enterprise'
      }
		});
    this.store = this.owner.lookup('service:store');
  });

  test('it renders main component', async function (assert) {
    const mockWorkscheduleList = await this.store.findAll('work-schedule');
    this.model = mockWorkscheduleList;
    await render(hbs`<Admin::WorkSchedules::ScheduleList @workScheduleList={{this.model}} />`);
    assert.equal(document.querySelector('.page-title h2').innerText, this.intl.t('fs.workload.work_schedule.title'), 'Title rendered');
    assert.dom('[data-test-id="create-work-schedule"]').exists();
    assert.dom('.work-schedule-feature-description').exists();
  });

  test('it should render existing work schedules', async function (assert) {
    const mockWorkscheduleList = await this.store.findAll('work-schedule');
    this.model = mockWorkscheduleList;
    await render(hbs`<Admin::WorkSchedules::ScheduleList @workScheduleList={{this.model}} />`);
    assert.equal(true, document.querySelector('[data-test-id="work-schedule-card-4"]').classList.contains('work-schedule-card-error'), 'deleted business calendar indicated');
    assert.dom(document.querySelector('[data-test-id="work-schedule-card-4"] .delete-workschedule')).exists();
    assert.dom(document.querySelector('[data-test-id="work-schedule-card-2"] .delete-workschedule')).doesNotExist();
  });

    test('it should delete the custom work schedules', async function (assert) {
    const mockWorkscheduleList = await this.store.findAll('work-schedule');
    this.model = mockWorkscheduleList;
    await render(hbs`<Admin::WorkSchedules::ScheduleList @workScheduleList={{this.model}} />`);
    await click(document.querySelector('[data-test-id="work-schedule-card-5"] .delete-workschedule'));
    await click('[data-test-id="activate-wlm-button"]');
    assert.dom(document.querySelector('[data-test-id="work-schedule-card-5"]')).doesNotExist();
  });


});

import Service from '@ember/service';
import ENV from 'freshservice/config/environment';
import Workload from 'freshservice/tests/pages/components/module-workloads/workload';

import { resolve } from 'rsvp';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render, click, fillIn } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";

const ROUTER_STUB = {
  params: {
    schedule_id: 2
  }
};

const MOCK_FETCH_SERVICE = Service.extend({
  request(path, options) {
    let response = null;
    this.setProperties({
      path,
      options
    });
    if (path === 'work-schedules/2/members?page=1&per_page=30&type=agents') {
      response = {
        "members": [
          {
            "email": "chris.blesson@freshworks.com",
            "id": 34,
            "name": "Chris Blesson"
          },
          {
            "email": "agent1@gmail.comm",
            "id": 41,
            "name": "agent one"
          },
          {
            "email": "agent2@gmail.com",
            "id": 42,
            "name": "agent two"
          },
          {
            "email": "agent3@gmail.com",
            "id": 43,
            "name": "agent three"
          },
          {
            "email": "agent4@gmail.com",
            "id": 44,
            "name": "agent four"
          },
          {
            "email": "agent5@gmail.com",
            "id": 45,
            "name": "agent five"
          },
          {
            "email": "agent6@gmail.com",
            "id": 46,
            "name": "agent six"
          },
          {
            "email": "agent7@gmail.com",
            "id": 47,
            "name": "agent seven"
          },
          {
            "email": "agent9@gmail.com",
            "id": 49,
            "name": "agent nine"
          },
          {
            "email": "agent10@gmail.com",
            "id": 50,
            "name": "agent ten"
          },
          {
            "email": "agent11@gmail.com",
            "id": 51,
            "name": "agent eleven"
          },
          {
            "email": "agent12@gmail.com",
            "id": 52,
            "name": "agent twelve"
          },
          {
            "email": "agent13@gmail.com",
            "id": 53,
            "name": "agent thirteen"
          },
          {
            "email": "agent14@gmail.com",
            "id": 54,
            "name": "agent fourteen"
          },
          {
            "email": "agent15@gmail.com",
            "id": 55,
            "name": "agent fifteen"
          },
          {
            "email": "agent16@gmail.com",
            "id": 56,
            "name": "agent sixteen"
          },
          {
            "email": "agent17@gmail.com",
            "id": 57,
            "name": "agent seventeen"
          },
          {
            "email": "agent18@gmail.com",
            "id": 58,
            "name": "agent eighteen"
          },
          {
            "email": "agent19@gmail.com",
            "id": 59,
            "name": "agent nineteen"
          },
          {
            "email": "agent20@gmail.com",
            "id": 60,
            "name": "agent twenty"
          },
          {
            "email": "agent21@gmail.com",
            "id": 61,
            "name": "agent twentyone"
          },
          {
            "email": "agent22@gmail.com",
            "id": 62,
            "name": "agent twentytwo"
          },
          {
            "email": "agent23@gmail.com",
            "id": 63,
            "name": "agent twentythree"
          }
        ],
        "meta": {
          "total_pages": 1,
          "total": 25,
          "page": 1
        }
      }
    }
    else if (path === 'work-schedules/2/members?page=1&per_page=30&type=pm_requesters') {
      response = {
        "members": [
          {
            "email": "user1@gmail.com",
            "id": 39,
            "name": "user one"
          },
          {
            "email": "user2@gmail.com",
            "id": 40,
            "name": "User2"
          },
          {
            "email": "chrisblesson@freshworks.com",
            "id": 96,
            "name": "Chrisblesson"
          },
          {
            "email": "chrisblesson2598@gmail.com",
            "id": 99,
            "name": "Chris Blesson inactive user"
          }
        ],
        "meta": {
          "total_pages": 1,
          "total": 4,
          "page": 1
        }
      }
    }
    return resolve(response);
  },
  json() {
    return [];
  },
  host: (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/` : '/api/_/'
})

module('Integration | Component | admin/work-schedules/edit-work-schedule', function (hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
		stubCurrentAccount({
			isSingleWsMode: false,
			currentWorkspaceId: 1,
			subscription: {
				subscription_plan: 'Pro'
			},
			temp_features: ['itsm_agent_availability']
		})
    this.store = this.owner.lookup('service:store');
    let router = this.owner.lookup("router:main");
    router.currentRoute = ROUTER_STUB;
    router.setupRouter();
  });

  test('it renders edit form', async function (assert) {
    this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
    let workSchedule = await this.store.find('work-schedule', 2);
    this.model = workSchedule;
    await render(hbs`<Admin::WorkSchedules::EditWorkSchedule @modelSchema={{this.model}} />`);
    assert.equal(document.querySelector('.page_layout__title-bar h2').innerText, this.intl.t('fs.workload.work_schedule.edit_work_schedule'));
    assert.equal(document.querySelector('.update-btn').innerText, this.intl.t('fs.common.update'), 'Shows update for edit flow');
  });

  test('it renders checks for default work schedule cases', async function (assert) {
    this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
    let workSchedule = await this.store.find('work-schedule', 2);
    this.model = workSchedule;
    await render(hbs`<Admin::WorkSchedules::EditWorkSchedule @modelSchema={{this.model}} />`);
    assert.ok(document.querySelector('[data-test-field-name="name"] input').hasAttribute('disabled'), 'Input should be disabled');
    assert.ok(document.querySelector('[data-test-field-name="description"] textarea').hasAttribute('disabled'), 'Input should be disabled');
    assert.equal(document.querySelector('.work-schedule-add-members .content').innerText, this.intl.t('fs.workload.work_schedule.default_work_schedule_banner'));
    assert.dom('.view-business-calendar').exists();
    assert.dom('[data-test-id="delete-members"]').doesNotExist();
  });

  test('it renders checks for custom  work schedule cases with business hours deleted', async function (assert) {
    this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
    let workSchedule = await this.store.find('work-schedule', 3);
    this.model = workSchedule;
    await render(hbs`<Admin::WorkSchedules::EditWorkSchedule @modelSchema={{this.model}} />`);
    assert.equal(document.querySelector('[data-test-field-name="name"] input').hasAttribute('disabled'), false);
    assert.equal(document.querySelector('[data-test-field-name="description"] textarea').hasAttribute('disabled'), false);
    assert.equal(document.querySelector('.work-schedule-add-members .content').innerText, this.intl.t('fs.workload.work_schedule.new_workschedule_info_message'));
    assert.dom('.view-business-calendar').doesNotExist();
    assert.dom('[data-test-id="delete-members"]').exists();
    assert.dom('.empty-business-calendar').exists();
    assert.equal(document.querySelector('.empty-business-calendar .content').innerText, this.intl.t('fs.workload.work_schedule.deleted_business_hours'));
    await click('[data-test-id="btn-cancel-schedule"]');
    assert.equal(document.querySelector('.work-schedule-popup-title').innerText, this.intl.t('fs.workload.work_schedule.delete_work_schedule'));
    await click('[data-test-id="delete-work-schedule-button"]');
  });

  test('it renders checks for custom  work schedule cases with business hours for agents tab', async function (assert) {
    this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
    let workSchedule = await this.store.find('work-schedule', 4);
    this.model = workSchedule;
    await render(hbs`<Admin::WorkSchedules::EditWorkSchedule @modelSchema={{this.model}} />`);
    assert.ok(Workload.totalHoursInfo.includes('mins'), 'Minutes is also included');
    assert.equal(document.querySelector('[data-test-field-name="name"] input').hasAttribute('disabled'), false);
    assert.equal(document.querySelector('[data-test-field-name="description"] textarea').hasAttribute('disabled'), false);
    assert.equal(document.querySelector('.work-schedule-add-members .content').innerText, this.intl.t('fs.workload.work_schedule.new_workschedule_info_message'));
    assert.dom('.view-business-calendar').exists();
    assert.dom('[data-test-id="delete-members"]').exists();
    assert.dom('.empty-business-calendar').doesNotExist();
    let currentCount = parseInt(document.querySelector('.work-schedule-agents [data-count="25"]').dataset.count);
    assert.equal(currentCount, 25);
    await click('.add-members-to-schedule');
    await click(document.querySelector('[data-test-field-name="agents"] .ember-power-select-trigger'));
    await click('[data-option-index="0"]');
    await click(document.querySelector('[data-test-field-name="agents"] .ember-power-select-trigger'));
    await click('[data-option-index="1"]');
    await click('[data-test-id="add-additional-members"]');
    assert.dom(document.querySelector('.work-schedule-agents [data-count="27"]')).exists();
    await click('[data-test-id="delete-members"]');
    assert.dom(document.querySelector('.work-schedule-agents [data-count="26"]')).exists();
    await click('.add-members-to-schedule');
    await click(document.querySelector('[data-test-field-name="agents"] .ember-power-select-trigger'));
    await click('[data-option-index="0"]');
    await click('[data-test-id="add-additional-members"]');
    await click('[data-test-id="delete-members"]');
  });

  test('it renders checks for custom  work schedule cases with business hours for requesters tab', async function (assert) {
    this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
    let workSchedule = await this.store.find('work-schedule', 4);
    this.model = workSchedule;
    await render(hbs`<Admin::WorkSchedules::EditWorkSchedule @modelSchema={{this.model}} />`);
    await click(document.querySelectorAll('.work-schedule-agents')[1]);
    let pmRequestersTab = document.querySelectorAll('.work-schedule-agents')[1];
    let currentCount = pmRequestersTab.querySelector('[data-count="4"]').dataset.count;
    assert.equal(currentCount, 4);
    await click('.add-members-to-schedule');
    await fillIn('.ember-power-select-trigger-multiple-input', 'user');
    await click('[data-option-index="0"]');
    await click('[data-test-id="add-additional-members"]');
    await click('[data-test-id="delete-members"]');
    await click('.add-members-to-schedule');
    await fillIn('.ember-power-select-trigger-multiple-input', 'user');
    await click('[data-option-index="0"]');
    await click('.update-btn');
  });

	test('it shows error flash if save work schedule api fails', async function (assert) {
		const errorFlash = spyFlashMessage('danger');
		String.prototype.fs_capitalize = function() {};
		this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
		let workSchedule = await this.store.find('work-schedule', 4);
		this.model = workSchedule;
		await render(hbs`<Admin::WorkSchedules::EditWorkSchedule @modelSchema={{this.model}} />`);
		await click('.members-list [data-test-id="delete-members"]');
		this.server.put('api/_/work-schedules/:id', { errors: [{ field: 'name', message: 'Duplicate schedule' }] }, 500);
		await click('.update-btn');
		assert.ok(errorFlash.calledOnce, 'Error flash is shown when save work schedule api fails');
		delete String.prototype.fs_capitalize;
	});

    test('it renders checks for create flow', async function (assert) {
    this.owner.register('service:fetch', MOCK_FETCH_SERVICE);
    let workSchedule = await this.store.find('work-schedule', 4);
    this.model = workSchedule;
    await render(hbs`<Admin::WorkSchedules::EditWorkSchedule @type="createWorkSchedule" @modelSchema={{this.model}} />`);
    assert.equal(document.querySelector('.page_layout__title-bar h2').innerText, this.intl.t('fs.workload.work_schedule.create_work_schedule'));
  });
});

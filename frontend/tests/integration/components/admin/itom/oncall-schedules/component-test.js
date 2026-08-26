import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { set } from '@ember/object';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import { t } from 'ember-intl/test-support';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { selectChoose } from 'ember-power-select/test-support';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { wsAccountSetup } from 'freshservice/mirage/helpers/workspace';
import workspace from "freshservice/utils/workspace";

import SCHEDULE_LIST from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/schedule';
import SCHEDULE_FORM from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/schedule-form';

const scheduleList = create(SCHEDULE_LIST);
const scheduleForm = create(SCHEDULE_FORM);

const TEST_USER = { 
	privileges: ['manage_schedules'],
	userData: {
		privileged_workspaces: { 
			manage_schedules: [1]
		}
	}
};

const PAGE_META = { page: 1, page_size: 30 };

const SCHEDULE_RECORDS_NUMBERS = 40;

async function renderComponent() {
	await render(hbs`<Admin::Itom::OncallSchedules @model={{this.model}} />`);
}

module(
	'Integration | Component | admin/itom/oncall-schedules',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			set(this, 'sinon', getSinonContext());
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/23');
			this.store = this.owner.lookup('service:store');
			await this.store.findAll('workspace');
			stubCurrentUser(TEST_USER);
			const TEST_ACCOUNT = wsAccountSetup(this.server, this.store);
			stubCurrentAccount({
				...TEST_ACCOUNT,
				getWorkspaceNameById(id) {
					const workspace = this.workspaces.find(
						(workspace) => workspace.id === id
					);
					return workspace?.name;
				},
				currentWorkspaceId: 23,
				isMultiWorkspaceMode: true,
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.sinon.restore();
		});

		test('it should load the schedule list page', async function (assert) {
			this.server.createList('schedule', 7);
			this.model = await this.store.query('schedule', PAGE_META);

			await renderComponent();

			assert.true(scheduleList.title.isVisible, 'Schedule title is visible');
			assert.true(
				scheduleList.addBtn.isVisible,
				'Add new schedule button is visible'
			);
			assert.true(scheduleList.searchSchedule.isVisible, 'Search schedule field is visible');
			assert.true(
				scheduleList.table.isVisible,
				'Schedule table got rendered successfully'
			);

			assert.equal(
				scheduleList.table.scheduleItems.objectAt(0).name,
				this.model.objectAt(0).name,
				'Schedule name is rendered'
			);

			assert.equal(
				scheduleList.table.scheduleItems.length,
				this.model.length,
				'All schedules are rendered successfully'
			);

			assert.equal(
				scheduleList.sidebar.objectAt(0).text,
				t('fs.oncall_schedule.schedule.side_bar.help_text_1'),
				'Help text 1 is rendered'
			);
			assert.equal(
				scheduleList.sidebar.objectAt(1).text,
				t('fs.oncall_schedule.schedule.side_bar.help_text_2', {attrs: `class="channel-link" target="_blank" rel="noopener noreferrer" href=https://support.freshservice.com/en/support/solutions/articles/50000003776-how-to-use-freshservice-on-call-management`}),
				'Help text 2 is rendered'
			);
		});

		test('it should display empty state if there are no schedules', async function (assert) {
			this.model = await this.store.query('schedule', PAGE_META);
			
			await renderComponent();

			assert.true(
				scheduleList.emptyState.isVisible,
				'No schedules are present'
			);
			assert.equal(
				scheduleList.emptyState.msg.text,
				t('fs.oncall_schedule.schedule.no_schedule_text'),
				'Empty message rendered'
			);
			assert.true(
				scheduleList.emptyState.createScheduleLink.isVisible,
				'Create schedule link is visible'
			);
		});

		test('it renders multiple pages schedules and should change number of records on change of page size', async function (assert) {
			this.server.createList('schedule', SCHEDULE_RECORDS_NUMBERS);
			this.model = await this.store.query('schedule', PAGE_META);

			await renderComponent();

			assert.equal(
				scheduleList.table.scheduleItems.length,
				PAGE_META.page_size,
				'Passed page size items are rendered successfully'
			);
			await scheduleList.nextPageBtn.click();

			assert.equal(
				scheduleList.table.scheduleItems.length,
				10,
				'Next page button works'
			);
			
			await clickTrigger(scheduleList.pageSize.dropdown.scope);
			await scheduleList.pageSize.menuItems.objectAt(0).click();

			assert.equal(
				scheduleList.table.scheduleItems.length,
				10,
				'10 schedules got rendered successfully'
			);
		});

		test('adding a new schedule works', async function (assert) {
			this.router = this.owner.lookup('service:router');
			this.sinon.stub(this.router, 'transitionTo');

			this.model = await this.store.query('schedule', PAGE_META);

			await renderComponent();

			await scheduleList.addBtn.click();

			await scheduleForm.form.input.fillIn('Schedule 1');
			await selectChoose(scheduleForm.form.agentGroup.scope, 'Database Team');

			await scheduleForm.saveBtn.click();

			assert.ok(
				this.router.transitionTo.calledWithMatch(
					'admin.itom.oncall-schedules.show.shift.new'
				),
				'Redirected to new shift page'
			);
		});

		test('When there are no schedules, it should open create new oncall schedule modal on click of link', async function (assert) {
			this.model = await this.store.query('schedule', PAGE_META);

			await renderComponent();
			await scheduleList.emptyState.createScheduleLink.click();

			assert.true(
				scheduleList.createScheduleModal.isVisible,
				'Create new schedule modal is open'
			);
		});

		test('Cancel button in new schedule form works', async function (assert) {
			this.server.createList('schedule', SCHEDULE_RECORDS_NUMBERS);
			this.model = await this.store.query('schedule', PAGE_META);

			await renderComponent();

			await scheduleList.addBtn.click();

			assert.true(
				scheduleList.createScheduleModal.isVisible,
				'Create schedule modal is visible'
			);

			await scheduleForm.cancelBtn.click();

			assert.false(
				scheduleList.createScheduleModal.isVisible,
				'Create schedule modal is not visible'
			);
		});
		
		test('schedule search works', async function (assert) {
			this.server.createList('schedule', SCHEDULE_RECORDS_NUMBERS);
			this.model = await this.store.query('schedule', PAGE_META);
			const scheduleName = this.model.objectAt(5).name;
			
			await renderComponent();

			await scheduleList.searchSchedule.fillIn(scheduleName);
			await scheduleList.triggerKeyUpOnSearchField({ which: 13 });

			assert.equal(
				scheduleList.table.scheduleItems.objectAt(0).name,
				scheduleName,
				'Searched schedule is rendered'
			);
		});
		
		test('clearing the search term should load original schedule list', async function (assert) {
			this.server.createList('schedule', SCHEDULE_RECORDS_NUMBERS);
			this.model = await this.store.query('schedule', PAGE_META);
			const scheduleName = this.model.objectAt(5).name;
			
			await renderComponent();
			
			await scheduleList.searchSchedule.fillIn(scheduleName);
			await scheduleList.triggerKeyUpOnSearchField({ which: 13 });
			await scheduleList.searchSchedule.fillIn('');
			await scheduleList.triggerKeyUpOnSearchField({ which: 13 });
			
			assert.equal(
				scheduleList.table.scheduleItems.length,
				PAGE_META.page_size,
				'Original schedules are rendered'
			);
			
			assert.equal(
				scheduleList.table.scheduleItems.objectAt(0).name,
				this.model.objectAt(0).name,
				'Schedule name matches with original list'
			);
		});
		
		test('it should show empty state when schedule search does not match', async function (assert) {
			this.server.createList('schedule', SCHEDULE_RECORDS_NUMBERS);
			this.model = await this.store.query('schedule', PAGE_META);

			await renderComponent();
			
			const term = '%zxz$$';
			await scheduleList.searchSchedule.fillIn(term);
			await scheduleList.triggerKeyUpOnSearchField({ which: 13 });

			assert.true(
				scheduleList.emptyState.isVisible,
				'No schedules are present'
			);
			assert.equal(
				scheduleList.emptyState.msg.text,
				t('fs.oncall_schedule.schedule.no_search_result', {term}),
				'Empty message rendered'
			);
		});
	}
);

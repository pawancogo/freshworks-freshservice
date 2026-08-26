import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { create } from 'ember-cli-page-object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import workspace from "freshservice/utils/workspace";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import ITEM from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/schedule-item';

const scheduleItem = create(ITEM);

const PAGE_META = { page: 1, page_size: 30 };

async function renderComponent() {
	await render(hbs`<Admin::Itom::OncallSchedules::ScheduleItem @schedule={{schedule}} />`);
}

const TEST_ACCOUNT = {
	features: ['oncall_scheduling'],
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 30,
};

module(
	'Integration | Component | admin/itom/oncall-schedules/schedule-item',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.sinon = getSinonContext();
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/30');
			stubCurrentAccount(TEST_ACCOUNT);
			
			this.server.createList('schedule', 7);
			const scheduleList = await this.store.query('schedule', PAGE_META);
			this.schedule = scheduleList.objectAt(0);
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.sinon.restore();
		});

		test('it should load schedule item', async function (assert) {
			await renderComponent();

			assert.equal(
				scheduleItem.name,
				this.schedule.name,
				'Schedule name is rendered'
			);
			assert.equal(
				scheduleItem.groupName,
				this.schedule.agentGroupName,
				'Group name is rendered'
			);
			assert.true(
				scheduleItem.calendarLink.isVisible,
				'Calendar link is visible'
			);
			assert.equal(
				scheduleItem.calendarLinkAttr,
				`/itil/calendar?type=oncall&group=${this.schedule.agentGroupId}`
			);
			assert.true(
				scheduleItem.invalidPhoneNumberIcon.isVisible,
				'Schedule has invalid phone number of agents'
			);
		});
	}
);

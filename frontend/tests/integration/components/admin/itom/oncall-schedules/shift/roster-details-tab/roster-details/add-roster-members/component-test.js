import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import {
	getSinonContext,
	setupSinonSandbox,
} from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { t } from 'ember-intl/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { clickTrigger } from 'ember-basic-dropdown/test-support/helpers';
import { setProperties, set } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { create } from 'ember-cli-page-object';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import workspace from "freshservice/utils/workspace";

import {
	getScheduleData,
	getNewShiftData,
} from 'freshservice/tests/integration/helpers/oncall-schedule/schedule';
import ROSTER_MEMBERS from 'freshservice/tests/pages/components/admin/itom/oncall-schedules/shift/roster-details/add-roster-members';

const rosterMembers = create(ROSTER_MEMBERS);

async function renderComponent() {
	await render(hbs`
		<FormFor
			@object={{this.shiftModel}}
			@class="ember-form"
			@onChange={{this.saveAction}} as |f|>
			
			<Admin::Itom::OncallSchedules::Shift::RosterDetailsTab::RosterDetails::AddRosterMembers
				@f={{f}}
				@rosterModel={{this.rosterModel}}
				@agentGroupId={{this.agentGroupId}}
				@onUpdate={{this.onUpdate}}
				@validateShiftAgentsPhoneNumber={{this.validateShiftAgentsPhoneNumber}}
				@rosterTypeCheck={{this.rosterTypeCheck}}
				@updateRosterCheck={{this.updateRosterCheck}}
			/>
		
		</FormFor>
	`);
}

module(
	'Integration | Component | admin/itom/oncall-schedules/shift/roster-details-tab/roster-details/add-roster-members',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.agentsGroups = this.owner.lookup('service:agentsGroups');

			set(this, 'sinon', getSinonContext());
			this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/30');

			const schedule = await getScheduleData.call(this);
			const shift = await getNewShiftData.call(this, schedule);

			const roster = shift.rosters.firstObject;

			setProperties(this, {
				saveAction: this.sinon.spy(),
				shiftModel: shift,
				rosterModel: roster,
				agentGroupId: schedule.agentGroupId,
				onUpdate: this.sinon.spy(),
				validateShiftAgentsPhoneNumber: this.sinon.spy(),
				rosterTypeCheck: {
					PRIMARY: false,
					SECONDARY: false,
					TERTIARY: false,
				},
				updateRosterCheck: this.sinon.spy(),
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.owner.destroy('service:agentsGroups');
			this.owner.destroy('service:oncall-schedule');
			this.sinon.restore();
		});
		
		function addAgentsToModel(limit) {
			let i=1;
			while(i<=limit){
				const member = {
					user: this.store.createRecord('agent', { name: `Support Agent ${i}` }),
					rosterType: 'PRIMARY',
					colorCode: '#ffffff',
				};
				const memberRecord = this.store.createRecord('member', member);
				memberRecord.set('id', i);
				this.shiftModel.rosters.objectAt(0).members.pushObject(memberRecord);
				i++;
			}
		}

		test('it renders add agent to roster component', async function (assert) {
			await renderComponent();

			assert.true(
				rosterMembers.container.isVisible,
				'Agent agent container is present'
			);
			assert.true(
				rosterMembers.container.field.isVisible,
				'Add agent field is visible'
			);
			assert.equal(
				rosterMembers.container.hintText,
				t('fs.oncall_schedule.shift.roster.add_member_note'),
				'Hint text is visible'
			);
		});

		test('Add agent button should save the agent in the roster', async function (assert) {
			await renderComponent();

			await clickTrigger(rosterMembers.container.agentDropdown.scope);
			await rosterMembers.container.agentList.objectAt(0).click();

			assert.true(
				rosterMembers.container.addBtn.isVisible,
				'Add agent button is present'
			);

			await rosterMembers.container.addBtn.click();

			assert.equal(
				rosterMembers.customLabel,
				t('fs.oncall_schedule.shift.roster.rotation_order'),
				'Roster custom label is visible'
			);
			assert.true(
				rosterMembers.savedAgentList.isVisible,
				'Roster agent list is present'
			);
			assert.equal(
				rosterMembers.savedAgentList.hintText,
				t('fs.oncall_schedule.shift.roster.change_roster_order')
			);
			assert.ok(this.onUpdate.called);
			assert.ok(this.validateShiftAgentsPhoneNumber.called);
		});

		test('select all should add all agents', async function (assert) {
			const oncallScheduleService = this.owner.lookup(
				'service:oncall-schedule'
			);
			const groupedAgents = this.agentsGroups
				.getAgentsByGroup(
					this.agentGroupId.toString(),
					oncallScheduleService.restrictBusinessAgents
				)
				.filter((agent) => {
					delete agent.disabled;
					return agent;
				});

			await renderComponent();

			await clickTrigger(rosterMembers.container.agentDropdown.scope);
			await rosterMembers.container.selectAllBtn.click();
			await rosterMembers.container.addBtn.click();

			assert.equal(
				rosterMembers.savedAgentList.items.length,
				groupedAgents.length,
				'All agents got added'
			);
			assert.ok(this.onUpdate.called);
			assert.ok(this.validateShiftAgentsPhoneNumber.called);
			assert.ok(this.updateRosterCheck.called);
		});

		test('it should remove agent on click of remove button', async function (assert) {
			addAgentsToModel.call(this, 1);
			await renderComponent();

			await rosterMembers.savedAgentList.items.objectAt(0).removeBtn.click();

			assert.equal(
				rosterMembers.savedAgentList.items.length,
				0,
				'agent is removed'
			);
			assert.ok(this.onUpdate.called);
			assert.ok(this.validateShiftAgentsPhoneNumber.called);
		});

		test('it should perform reordering of added agents', async function (assert) {
			addAgentsToModel.call(this, 3);
			await renderComponent();

			const agentName =
				rosterMembers.savedAgentList.items.objectAt(0).agentName;
			await rosterMembers.savedAgentList.lib.sort(0, 1, false);

			assert.notEqual(
				rosterMembers.savedAgentList.items.objectAt(0).agentName,
				agentName,
				'First agent is reordered'
			);
			assert.equal(
				rosterMembers.savedAgentList.items.objectAt(1).agentName,
				agentName,
				'First agent is in the 2nd place after reorder'
			);
			assert.ok(this.onUpdate.called);
			assert.ok(this.validateShiftAgentsPhoneNumber.called);
		});

		test('it should show agent list if existing members are present in the shift', async function (assert) {
			addAgentsToModel.call(this, 1);
			await renderComponent();

			assert.equal(
				rosterMembers.savedAgentList.items.length,
				1,
				'Agent is present'
			);
		});

		test('it should show agent limit warning', async function (assert) {
			addAgentsToModel.call(this, 25);
			await renderComponent();
			await clickTrigger(rosterMembers.container.agentDropdown.scope);
			await rosterMembers.container.selectAllBtn.click();
			assert.equal(
				rosterMembers.container.agentLimit,
				t('fs.oncall_schedule.shift.roster.max_agent_limit'),
				'Max agent limit reached'
			);
		});
	}
);

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { A } from '@ember/array';
import { inject as service } from '@ember/service';
import { run } from '@ember/runloop';

import dragDropLib from 'freshservice/utils/drag-sort-lib';
import SCHEDULE_CONSTANTS from 'freshservice/constants/admin/itom/oncall-schedules';
import hashCode from 'freshservice/utils/hash-code';
import { ROSTER_TYPE_MAP } from 'freshservice/constants/admin/itom/shift';

const PERMISSIBLE_NUMBER_OF_AGENTS = 25;
export default class OncallScheduleShiftRosterMemberComponent extends Component {
	agentColorCount = SCHEDULE_CONSTANTS.AGENT_AVATAR_BG_COLORS_COUNT;
	permissibleNoOfAgents = PERMISSIBLE_NUMBER_OF_AGENTS;
	rosterTypeMap = ROSTER_TYPE_MAP;
	
	fieldOptions = {
		notRemoveSelectedOption: true
  };

	@service agentsGroups;
	@service store;
	@service('oncall-schedule') oncallScheduleService;

	@tracked groupedAgents;
	@tracked savedAgentList = A([]);
	@tracked memberListObj = {
		members: A([]),
	};
	@tracked isNoOfAgentsLimitReached = false;
	
	constructor() {
		super(...arguments);
		this.groupedAgents = this.agentsGroups
			.getAgentsByGroup(
				this.args.agentGroupId.toString(),
				this.oncallScheduleService.restrictBusinessAgents
			)
			.map((agent) => {
				delete agent.disabled;
				return agent;
			});

		this.args.rosterModel.members
			.forEach((member) => {
				if (member.id) {
					this.savedAgentList.pushObject(member.get('user'));
				}
			});
	}

	/**
	 * Add border class to the agent container
	 * @param {*} ele
	 * @param {*} args
	 */
	@action
	setAgentColor(ele, args) {
		const name = args[0];
		const hash = hashCode(name);
		ele.classList.add(`border-col-${Math.abs(hash % 25)}`);
	}

	/**
	 * Check for number of agents exceeded or not
	 */
	@action
	checkAgentListLimit() {
		this.isNoOfAgentsLimitReached = this.memberListObj.members.length + this.savedAgentList.length === this.permissibleNoOfAgents;
		this.args.updateRosterCheck(this.args.rosterModel.rosterType, false);
	}

	/**
	 * Action for clicking ADD button
	 * It picks the savedAgentList list and appends the newly memberListObj,
	 * It creates a member record and pushes in the roster model
	 * Resets the dropdown and clears memberListObj
	 */
	@action
	onSaveAgents() {
		set(
			this,
			'savedAgentList',
			this.savedAgentList
				? A([...this.savedAgentList, ...this.memberListObj.members])
				: this.memberListObj.members
		);
		
		const membersToAdd = this.memberListObj.members.map((agent) => {
			const member = {};
			const user = this.store.peekRecord('agent', agent.id);
			member.user = user ? user : this.store.createRecord('agent', agent);
			member.rosterType = this.args.rosterModel.rosterType;
			member.colorCode = '#ffffff';
			set(
				member.user,
				'invalidIcon',
				!this.oncallScheduleService.isValidUserContact(agent)
					? 'exclamation-circle'
					: ''
			);
			return this.store.createRecord('member', member);
		});
		
		this.args.rosterModel.members.pushObjects(membersToAdd);
		
		//Resetting the dropdown
		set(this.memberListObj, 'members', A([]));
		this.args.onUpdate();
		this.args.onRosterChange?.(); // Mark roster as changed

		this.args.validateShiftAgentsPhoneNumber(); //For phone validation
		
		run.later(() => {
			const $agentListContainer = document.querySelector('.dragSortList');
			$agentListContainer.scrollTo({ top: $agentListContainer.scrollHeight, behavior: 'smooth' });
		}, 50);
	}

	/**
	 * Filters out the agent from the model
	 * @param {*} item
	 * @param {*} index
	 */
	@action
	onRemoveAgent(item, index) {
		this.savedAgentList.removeAt(index);
		this.args.rosterModel.members.removeAt(index);
		this.checkAgentListLimit();
		this.args.onUpdate();
		this.args.onRosterChange?.(); // Mark roster as changed
		this.args.validateShiftAgentsPhoneNumber(); //For phone validation
	}

	@action
	agentDragStart({ event, element }) {
		if (event && element) {
			dragDropLib.updateElementPosition(event, element, '.agent-content');
		}
	}

	@action
	agentDragEnd({ sourceList, sourceIndex, targetList, targetIndex }) {
		let memberModels = A([]);
		dragDropLib.updateReorderPositions(
			{
				sourceList,
				sourceIndex,
				targetList,
				targetIndex,
				reorderPosition: this.reorderPosition,
			},
			{}
		);
		this.savedAgentList.forEach((agent) => {
			let selectedmember = this.args.rosterModel.members.find((member) => member.user.get('id') == agent.get('id'));
			memberModels.pushObject(selectedmember);
			this.args.rosterModel.members.removeObject(selectedmember);
		});
		set(this.args.rosterModel, 'members', memberModels);
		this.args.onUpdate();
		this.args.onRosterChange?.(); // Mark roster as changed
		this.args.validateShiftAgentsPhoneNumber(); //For phone validation
	}
	
	/**
	 * Used in beforeComponent for selecting all members,
	 * membersCanBeAdded --> Calculating how many more members can be added in the roster
	 */
	@action
	selectAllMember() {
		let membersCanBeAdded = this.permissibleNoOfAgents - (this.memberListObj.members.length + this.savedAgentList.length);
    membersCanBeAdded = membersCanBeAdded >= this.groupedAgents.length ? this.groupedAgents.length : membersCanBeAdded;
    const agents = this.groupedAgents.slice(0, membersCanBeAdded);
		set(this.memberListObj, 'members', agents);
		this.checkAgentListLimit();
	}
}

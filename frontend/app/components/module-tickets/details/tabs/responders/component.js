import Component from '@glimmer/component';
import EmberObject, { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import { validator, buildValidations } from 'ember-cp-validations';
import TimeUtil from 'freshservice/utils/time-util';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import {
	ON_CALL_RESPONDER_STATUS_LABEL_MAPPING,
	ON_CALL_RESPONDER_STATUS,
} from 'freshservice/constants/admin/itom/oncall-schedules';

const LOAD_RESPONDER_DELAY_DURATION = 1000;
const MAX_TYPE_RESPONDERS = 5;

function responderValidator(value, options) {
	const context = options.currentContext;
	let intl = context.intl;
	let selectedGroups = 0,
		selectedAgents = 0;
	value.forEach((choice) => {
		if (choice.constructor.modelName === 'group') {
			selectedGroups++;
		} else {
			selectedAgents++;
		}
	});
	if (
		selectedGroups > context.noOfGroupsCanBeAdded ||
		selectedAgents > context.noOfAgentsCanBeAdded
	) {
		return intl.t('fs.tickets.oncall_details.message.max_limit_reached');
	}
	return true;
}

export default class ModuleTicketsDetailsTabsOncallDetailsComponent extends Component {
	@service agentsGroups;
	@service flashMessages;
	@service intl;
	@service store;
	@service dateTimeFormats;
	@service moment;
	@service tickets;
	@service currentAccount;
	@service workspaces;

	@tracked responderList = [];
	@tracked oncallGroupDetails;
	@tracked showOncallCard = false;
	@tracked agentResponderGroups = [];
	@tracked assignedGroup;
	@tracked assignedAgent;
	@tracked isResponderLoading = false;
	@tracked formScope = {
		showErrorMessage: true,
	};
	@tracked responderListObject = {};

	ticketModel = this.args.model;
	_delayFetchResponderRunLoop;
	reloadResponders = false;
	oncallResponderStatus = ON_CALL_RESPONDER_STATUS;
	scheduleRoute = EMBER_ROUTES.oncall_schedule;
	addRespondersDropdownTabs = ['agentGroups', 'agents'];
	noOfGroupsCanBeAdded;
	noOfAgentsCanBeAdded;

	get isAddResponderBtnDisabled() {
		return this.responderListObject.validations.isInvalid;
	}

	get maxLimitNote() {
		return `${this.intl.t(
			'fs.tickets.oncall_details.message.max_limit'
		)}${this.intl.t(
			'fs.tickets.oncall_details.max_oncall_responder_limit_2'
		)}`;
	}

	get isAddResponderFieldDisabled() {
		const isInvalidTicket =
			!this.ticketModel.isActive ||
			this.ticketModel.deleted ||
			this.ticketModel.spam;
		return (
			this.responderList.length === MAX_TYPE_RESPONDERS * 2 || isInvalidTicket
		);
	}

	get showNonOncallGroupBadge() {
		return !!this.assignedGroup;
	}

	get oncallGroupName() {
		const group = this.oncallGroupDetails?.group_id
			? this.store.peekRecord('group', this.oncallGroupDetails.group_id)
			: '';
		return group?.name;
	}

	get oncallGroupStatus() {
		return this.oncallGroupDetails
			? ON_CALL_RESPONDER_STATUS_LABEL_MAPPING(this.intl)[
					this.oncallGroupDetails.status.id
			  ]
			: '';
	}

	get oncallAcknowledgedAt() {
		return this.oncallGroupDetails
			? this.timeFormat(this.oncallGroupDetails.acknowledgedAt)
			: '';
	}

	get oncallAcknowledgedBy() {
		const agent = this.oncallGroupDetails.acknowledgedBy
			? this.store.peekRecord('agent', this.oncallGroupDetails.acknowledgedBy)
			: '';
		return agent?.name;
	}

	get scheduleId() {
		const group = this.oncallGroupDetails.group_id
			? this.store.peekRecord('group', this.oncallGroupDetails.group_id)
			: '';
		return group?.ocsScheduleId;
	}

	constructor() {
		super(...arguments);
		this.args.additionalOps?.getResponders();
		this.createValidation();
	}

	@(task(function* (responderIds) {
		this.isResponderLoading = true;
		yield this.ticketModel
			.addOncallResponders(responderIds)
			.then(() => {
				if (!this.ticketModel.isOncall) {
					this.store.pushPayload({
						ticket: {
							id: this.ticketModel.id,
							acknowledged_at: null,
							acknowledged_by_id: null,
							is_oncall: true,
						},
					});
				}
				this._delayFetchResponderRunLoop = run.later(() => {
					set(this, 'responderListObject.responders', A([]));
					this.flashMessages.success(
						this.intl.t('fs.tickets.oncall_details.add_responder_success_msg')
					);
					this.args.additionalOps?.getResponders();
				}, LOAD_RESPONDER_DELAY_DURATION);
			})
			.catch(() => {
				this.isResponderLoading = false;
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}).drop())
	addResponderGroup;

	@(task(function* () {
		this.isResponderLoading = true;
		yield this.agentsGroups.taskInstance;
		if (this.tickets.getResponders.isRunning) {
			yield this.tickets.getResponders.perform(
				this.ticketModel.displayId,
				this.currentAccount.isMultiWorkspaceMode && this.model.workspaceId
			);
		}
		this.renderResponderGroups(this.ticketModel.additionalData);
	}).drop())
	initTask;

	filterAgentGroupList() {
		this.agentResponderGroups = this.filterGroups(this.agentsGroups.groups);
	}

	/**
	 * Filter agents which are already part of responder list
	 * @param {*} agents
	 * @returns
	 */
	filterAgents(agents = []) {
		return agents.filter(agent => {
			return (agent.workspaceIds?.includes(parseInt(this.ticketModel.workspaceId)) &&
				!this.responderList.some(
					(responder) => +agent.id === responder.user?.id
				));
		});
	}

	/**
	 * This will filter based on ocs id and ticket ws id
	 * @param {*} groups
	 * @returns
	 */
	filterGroups(groups = []) {
		return groups.filter((group) => {
			if (
				parseInt(group.workspaceId) !== parseInt(this.ticketModel.workspaceId)
			) {
				return false;
			}
			if (group.ocsScheduleId != null) {
				const isGroupExist = this.responderList.some(
					(responder) => +group.id === responder.group_id
				);
				if (this.oncallGroupDetails?.group_id === +group.id && !isGroupExist) {
					return false;
				}
				return !isGroupExist;
			}
		});
	}

	isOnCallGroupAssigned(agentGroup, agent) {
		this.showOncallCard = !!agentGroup.ocsScheduleId;
		this.assignedGroup = '';
		this.assignedAgent = '';
		if (!this.showOncallCard) {
			this.assignedGroup = agentGroup?.name;
			this.assignedAgent = agent?.name;
		}
	}

	/**
	 * Create a custom validator for add responders dropdown
	 */
	createValidation() {
		let validation = buildValidations({
			responders: [
				validator(responderValidator, {
					currentContext: this,
					dependentKeys: ['responderListObject.responders'],
				}),
			],
		});

		// eslint-disable-next-line ember/no-classic-classes, ember/avoid-leaking-state-in-ember-objects 
		this.responderListObject = EmberObject.extend({ responders: [] })
			.extend(validation)
			.create(getOwner(this).ownerInjection());
	}

	/**
	 * Sort responder list based on acknowledgedAt date
	 */
	sortResponderList() {
		this.responderList.sort((a, b) => {
			if (a.acknowledgedAt === null && b.acknowledgedAt === null) return 0;
			// If a is null, it should go after b
			if (a.acknowledgedAt === null) return 1;
			// If b is null, it should go after a
			if (b.acknowledgedAt === null) return -1;
			return new Date(b.acknowledgedAt) - new Date(a.acknowledgedAt);
		});
	}

	@action
	renderResponderGroups(incidentNotificationsModel = {}) {
		this.isResponderLoading = false;
		this.showOncallCard = false;
		this.oncallGroupDetails = null;
		this.responderList = [];
		this.noOfGroupsCanBeAdded = MAX_TYPE_RESPONDERS;
		this.noOfAgentsCanBeAdded = MAX_TYPE_RESPONDERS;

		if (incidentNotificationsModel?.groupNotifications) {
			this.responderList = incidentNotificationsModel.groupNotifications
				.filter((responder) => responder.responder_group)
				.toArray();
			this.responderList = this.responderList.map((responder) => {
				set(responder, 'assignedTo', this.ticketModel.responderId);
				return responder;
			});
			this.oncallGroupDetails =
				incidentNotificationsModel.groupNotifications.find(
					(responder) => !responder.responder_group
				);
			if (this.oncallGroupDetails)
				set(
					this.oncallGroupDetails,
					'assignedTo',
					this.ticketModel.responderId
				);
			const groupNotificationLength = incidentNotificationsModel.groupNotifications.length;
			const additionalGroupsLength = MAX_TYPE_RESPONDERS - groupNotificationLength;
			//Since there can be 1 entry in groupNotifications with is_responder false, we can add 1 more group responder
			this.noOfGroupsCanBeAdded = this.oncallGroupDetails ? additionalGroupsLength + 1 : additionalGroupsLength;
		}
		if (incidentNotificationsModel?.agentNotifications?.length) {
			this.responderList = this.responderList.concat(
				incidentNotificationsModel.agentNotifications.toArray()
			);
			this.noOfAgentsCanBeAdded = MAX_TYPE_RESPONDERS - incidentNotificationsModel.agentNotifications.length;
		}
		this.sortResponderList();

		const agentGroup = this.ticketModel.groupId
			? this.store.peekRecord('group', this.ticketModel.groupId)
			: '';
		const agent = this.ticketModel.responderId
			? this.store.peekRecord('agent', this.ticketModel.responderId)
			: '';

		if (!!agentGroup?.ocsScheduleId && !this.oncallGroupDetails) {
			this.oncallGroupDetails = {
				group_id: this.ticketModel.groupId,
				acknowledgedAt: this.ticketModel.acknowledgedAt,
				updatedAt: '',
				acknowledgedBy: this.ticketModel.acknowledgedById,
				assignedTo: this.ticketModel.responderId,
				status: { id: 0, name: '0' },
				shifts: [],
			};
		}
		this.filterAgentGroupList();
		this.isOnCallGroupAssigned(agentGroup, agent);
	}

	@action
	filterOptions(moduleOptions) {
		return moduleOptions.map((module) => {
			if (module.id === 'agentGroups') {
				return {
					...module,
					options: this.filterGroups(module.options),
				};
			} else if(module.id === 'agents') {
				return {
					...module,
					options: this.filterAgents(module.options),
				};
			}
			return {
				...module,
				options: module.options,
			};
		});
	}

	@action
	onSaveResponders() {
		let groupIds = [],
			userIds = [];
		this.responderListObject.responders.forEach((choice) => {
			if (choice.constructor.modelName === 'group') {
				groupIds.push(+choice.id);
			} else {
				userIds.push(+choice.id);
			}
		});
		const responderIds = {
			group_ids: groupIds,
			user_ids: userIds
		}
		this.addResponderGroup.perform(responderIds);
	}

	timeFormat(value) {
		const format = this.dateTimeFormats.getFormat['dateTimeWithoutSecsAt'];
		return value ? TimeUtil.formatDate(value, format, this.moment) : '';
	}

	willDestroy() {
		super.willDestroy(...arguments);
		run.cancel(this._delayFetchResponderRunLoop);
	}
}
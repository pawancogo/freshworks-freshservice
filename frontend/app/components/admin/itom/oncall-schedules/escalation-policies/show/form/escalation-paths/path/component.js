import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import EmberObject, { action, set } from '@ember/object';
import { htmlSafe } from '@ember/template';
import { validator, buildValidations } from 'ember-cp-validations';

import svgJar from 'freshservice/helpers/svg-jar';
import {
	ON_CALL_MEMBERS_GROUPS,
	EP_NOTIFIER_TYPES,
	NOTIFY_TIME_UNITS_OPTIONS,
	NOTIFIERS_AGENT_ATTRS,
	NOTIFY_INTERVAL_IN_MINS,
	NOTIFIER_COUNT,
} from 'freshservice/constants/admin/itom/escalation-policy-form';

export default class AdminItomOnCallSchedulesEPEscalationPathNotifyComponent extends Component {
	notifyTimeFormatDD = NOTIFY_TIME_UNITS_OPTIONS(this.intl);
	onCallMembersGroups = ON_CALL_MEMBERS_GROUPS(this.intl);
	agentGroupName = htmlSafe(
		svgJar.compute(['headphone'], { class: 'ember-svg size-12 mr8' }) +
			this.intl.t('fs.modules.Agents')
	);
	onCallMemberGroupName = htmlSafe(
		svgJar.compute(['calendar-time'], { class: 'ember-svg size-12 mr8' }) +
			this.intl.t('fs.oncall_schedule.ep.show.ep.on_call_members')
	);

	@service intl;
	@service store;
	@service currentUser;
	@service currentAccount;
	@service('agents-groups') agentsGroupsService;
	@service('oncall-schedule') oncallScheduleService;

	@tracked notifiersOptions;
	@tracked notifiersSelectedTab=0;
	@tracked epIntervalObject;
	@tracked epNotifiersObject;

	get hasNoManageAbility() {
		return !this.currentUser.hasAbility('manage_schedules');
	}

	get notifyText() {
		const separator = '|';
		const str = this.intl.t('fs.oncall_schedule.ep.show.ep.notify', {
			users: separator,
			channels: separator,
			time: separator,
		});
		const strArr = str.split(separator);
		return { notify: strArr[0], via: strArr[1], after: strArr[2] };
	}

	constructor() {
		super(...arguments);
		this.setNotifiersOptions();
		this.setNotifiersObject();
		this.setIntervalObject();
	}

	setNotifiersOptions() {
		const restrictBusinessAgents = this.oncallScheduleService.restrictBusinessAgents;
		const allAgents = this.agentsGroupsService.getAgentObjectsByWorkspace(+this.currentAccount.currentWorkspaceId);
		const agents = allAgents
			.filter((agent) => !agent.deleted && (restrictBusinessAgents ? !agent.businessAgent : true))
			.map((agent) => {
				return {
					id: agent.id,
					label: this.getAgentLabel(agent),
					agent: true,
					user: agent,
				};
			});
		const onCallMemberOptions = {
			name: this.onCallMemberGroupName,
			options: this.onCallMembersGroups.fieldChoices,
			groupName: 'oncall_members'
		}

		const agentOptions = {
			name: this.agentGroupName,
			options: agents,
			groupName: 'agents'
		};

		this.notifiersOptions = [onCallMemberOptions, agentOptions];
	}

	setIntervalObject() {
		let notify_interval = this.args.model.notify_interval,
			unit;
		if (
			notify_interval % NOTIFY_INTERVAL_IN_MINS.HOUR ||
			notify_interval < NOTIFY_INTERVAL_IN_MINS.HOUR
		) {
			unit = 'mins';
		} else {
			unit = 'hours';
			notify_interval = notify_interval / NOTIFY_INTERVAL_IN_MINS.HOUR;
		}
		const validations = buildValidations({
			notify_interval: validator('number', {
				allowString: true,
				gte: 0,
				lte: NOTIFY_INTERVAL_IN_MINS.ONE_DAY,
			}),
		});
		this.epIntervalObject = EmberObject.extend({ notify_interval, unit })
			.reopen(validations)
			.create(getOwner(this).ownerInjection());
	}

	setNotifiersObject() {
		const notifiersAll = this.args.model.escalation_policy_path_notifiers?.map((notifier) => {
			return notifier.notifier_type === EP_NOTIFIER_TYPES.SHIFT_ROSTER
				? `r${notifier.roster_type}`
				: notifier.notifier.product_user_id;
		}) || [];

		const validations = buildValidations({
			notifiers: [
				validator('presence', { presence: true, ignoreBlank: true }),
				validator('length', {
					min: NOTIFIER_COUNT.ESCALATION_PATH.min,
					max: NOTIFIER_COUNT.ESCALATION_PATH.max,
				}),
			],
		});

		this.epNotifiersObject = EmberObject.extend({ notifiers: notifiersAll })
			.reopen(validations)
			.create(getOwner(this).ownerInjection());
	}

	getAgentLabel(agent) {
		return htmlSafe(`
			<div class='notifier-name'>${agent.name}</div>
			<div class='btn-link'>${agent.email}</div>
		`);
	}

	@action
	canInitiallyOpened() {
		const isOpened = this.args.model.initiallyOpened;
		this.args.model.initiallyOpened = false;
		return isOpened;
	}

	@action
	onNotifierChange(model, fieldName, value) {
		const notifiers = value.map((notifierId) => {
			const agent = this.agentsGroupsService.getAgent(notifierId);
			if (agent) {
				const agent = this.agentsGroupsService.getAgent(notifierId);
				const userObj = Object.keys(NOTIFIERS_AGENT_ATTRS).reduce((obj, key) => {
					obj[NOTIFIERS_AGENT_ATTRS[key]] = agent[key] ? String(agent[key]) : '';
					return obj;
				}, { agent: true });
				return {
					notifier: userObj,
					notifier_type: EP_NOTIFIER_TYPES.AGENT,
					roster_type: -1,
				};
			} else {
				const roasterType = this.onCallMembersGroups.fieldChoices.find(
					(member) => member.id === notifierId
				);
				return  {
					notifier: null,
					notifier_type: EP_NOTIFIER_TYPES.SHIFT_ROSTER,
					roster_type: roasterType.roster_type,
				};
			}
		});
		set(this.args.model, 'escalation_policy_path_notifiers', notifiers);
	}

	@action
	onUpdateInterval(model, fieldName, value) {
		const conversionUnit = model.unit === 'hours'
			? NOTIFY_INTERVAL_IN_MINS.HOUR
			: NOTIFY_INTERVAL_IN_MINS.MIN;
		this.args.model[fieldName] = value * conversionUnit;
		set(model, fieldName, value);
	}

	@action
	onUpdateIntervalUnit(model, fieldName, value) {
		const conversionUnit = (model.unit === 'hours'
			? NOTIFY_INTERVAL_IN_MINS.HOUR
			: NOTIFY_INTERVAL_IN_MINS.MIN);
		this.args.model.notify_interval = model.notify_interval * conversionUnit;
		set(model, fieldName, value);
	}

	@action
	onChangeTabNotifiers(tab) {
		this.notifiersSelectedTab = tab;
	}
}

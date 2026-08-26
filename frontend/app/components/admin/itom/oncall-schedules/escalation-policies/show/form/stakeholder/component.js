import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { getOwner } from "@ember/application";
import { inject as service } from '@ember/service';
import EmberObject, { action } from '@ember/object';
import { htmlSafe } from '@ember/template';
import { A } from '@ember/array';
import { reads } from 'macro-decorators';
import { task, timeout, all } from 'ember-concurrency';
import { validator, buildValidations } from 'ember-cp-validations';

import svgJar from 'freshservice/helpers/svg-jar';
import {
	STAKEHOLDER_NOTIFY_IN_MINS,
	NOTIFIERS_AGENT_ATTRS,
	NOTIFIERS_REQUESTERS_ATTRS,
	NOTIFIER_COUNT
} from 'freshservice/constants/admin/itom/escalation-policy-form';

export default class AdminItomOnCallSchedulesEPStakeholderComponent extends Component {


	notificationChannels = this.args.schema.fieldOptions.notificationChannels;
	notifyMins = STAKEHOLDER_NOTIFY_IN_MINS;
	agentGroupName = htmlSafe(
		svgJar.compute(['headphone'], { 'class': 'ember-svg size-12 mr8' })
		+ this.intl.t('fs.modules.Agents')
	)

	requesterGroupName = htmlSafe(
		svgJar.compute(['person'], { 'class': 'ember-svg size-12 mr8' })
		+ this.intl.t('fs.modules.Requesters')
	)

	tabs = [{
		id: 'agents',
		labelKey: 'fs.modules.Agents',
		label: this.agentGroupName
	}, {
		id: 'requesters',
		labelKey: 'fs.modules.Requesters',
		label: this.requesterGroupName
	}];

	@service intl;
	@service store;
	@service('agents-groups') agentsGroupsService;
	@service currentAccount;
	@service currentUser;
	@tracked shNotifiersObject;
	@service('oncall-schedule') oncallScheduleService;
	@reads('args.model.stakeholders') stakeholdersModel;

	@tracked debounceTimer;
	@tracked agentRequesterSearchResult;
	@tracked initialRequesters;
	@tracked initialAgents;
	@tracked notifiers;
	@tracked currentActiveTab = this.tabs[0].id;

	get shText() {
		const separator = '|';
		const str = this.intl.t('fs.oncall_schedule.ep.show.sh.notify', { users: separator, channels: separator, time: separator });
		const strArr = str.split(separator)
		return { inform: strArr[0], via: strArr[1], after: strArr[2], mins: strArr[3] };
	}

	get hasNoManageAbility() {
		return !this.currentUser.hasAbility('manage_schedules');
	}

	constructor() {
		super(...arguments);
		this.loadInitialNotifiers.perform();
		this.createNotifierModel();
	}

	createNotifierModel() {
		const shIds = this.args.model.stakeholders.notifiers?.map(sh => String(sh.product_user_id)) || [];
		this.shNotifiersObject = EmberObject.extend({ notifiers: shIds }).create(getOwner(this).ownerInjection());
		this.setNotifiersValidations(this.args.model.stakeholders.channels.length === 0)
	}

	setNotifiersValidations(isDisabled = false) {
		const validations = buildValidations({
			notifiers: [
				validator('presence', { presence: true, disabled: isDisabled }),
				validator('length', {
					min: NOTIFIER_COUNT.STAKEHOLDERS.min,
					max: NOTIFIER_COUNT.STAKEHOLDERS.max,
					disabled: isDisabled
				})
			]
		});
		this.shNotifiersObject.reopen(validations);
	}

	@task(function* () {
		const restrictBusinessAgents = this.oncallScheduleService.restrictBusinessAgents;
		const allAgents = yield this.agentsGroupsService.getAgentObjectsByWorkspace(+this.currentAccount.currentWorkspaceId);
		const agents = allAgents.filter(agent => !agent.deleted && (restrictBusinessAgents ? !agent.businessAgent : true)).map(agent => {
			return { id: agent.id, agent: true, label: this.getUserLabel(agent), user: agent, name: agent.displayName, email: agent.email };
		});
		this.initialAgents = A(agents);
		const userIds = this.args.model.stakeholders.notifiers?.filter(sh => !sh.agent).map(sh => sh.product_user_id) || [];
		userIds.length && (yield this.store.query('requester', { id: String(userIds), reqType: 'userIds' }));
		const requesters = yield this.store.findAll('requester');

		this.initialRequesters = requesters.map(requester => {
			return { id: requester.id, user: requester, label: this.getUserLabel(requester) };
		});
		let [agentResult = [], requesterResult = []] = this.pushSelectedNotifiers(this.initialAgents, this.initialRequesters);
		this.setNotifierOptions(agentResult, requesterResult);
	}).restartable() loadInitialNotifiers;

	@task(function* (term) {
		clearTimeout(this.debounceTimer);
		this.debounceTimer = yield timeout(300);

		let agentRequesterResult = yield all([
			this.agentsGroupsService.filterAgents(term, ['name', 'email'], this.initialAgents),
			this.store.query('requester', {
				searchTerm: term,
				reqType: 'autoCompleteURL'
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			})
		]);
		let [agentSearchResult = [], requesterSearchResult = []] = agentRequesterResult;
		requesterSearchResult = requesterSearchResult.toArray?.() || [];
		
		let [agentResult = [], requesterResult = []] = this.pushSelectedNotifiers(agentSearchResult, requesterSearchResult);
		requesterResult = requesterResult.map(requester => {
			// Since requesterResult will have both selected requesters and searched requester.
			// 1 object will have requester.user and another will just have requester
			const req = requester.user || requester;
			return { id: requester.id, user: req, label: this.getUserLabel(req) };
		});
		this.setNotifierOptions(agentResult, requesterResult);

	}).restartable() searchNotifiers;

	pushSelectedNotifiers(agents, requesters) {

		const selectedAgents = this.args.model.stakeholders.notifiers?.filter(sh => sh.agent)
			.map(sh => {
				const agent = this.store.peekRecord('agent', sh.product_user_id);
				return { id: agent.id, agent: true, user: agent, label: this.getUserLabel(agent) }
			}) || [];
		const selectedRequesters = this.args.model.stakeholders.notifiers?.filter(sh => !sh.agent)
			.map(sh => {
				const requester = this.store.peekRecord('requester', sh.product_user_id);
				return { id: requester.id, user: requester, label: this.getUserLabel(requester) }
			}) || [];
		const agentsMap = new Map([...agents, ...selectedAgents].map(agent => [agent.id, agent]));
		const uniqueAgents = [...agentsMap.values()];
		const requestersMap = new Map([...requesters, ...selectedRequesters].map(requester => [requester.id, requester]));
		const uniqueRequesters = [...requestersMap.values()];

		return [uniqueAgents, uniqueRequesters];
	}

	setNotifierOptions(agents, requesters) {
		this.notifiers = [
			{ id: this.tabs[0].id, name: this.agentGroupName, options: agents, groupName: this.tabs[0].id },
			{ id: this.tabs[1].id, name: this.requesterGroupName, options: requesters, groupName: this.tabs[1].id }
		];
	}

	getUserLabel(user) {
		return htmlSafe(`
			<div class='notifier-name'>${user.name}</div>
			<div class='btn-link'>${user.email || user.primaryEmail}</div>
		`)
	}

	@action
	onNotifiersChange(model, fieldName, value) {
		this.args.model.stakeholders.notifiers = value.map(shId => {
			const agent = this.agentsGroupsService.getAgent(shId);
			if (agent) {
				return Object.keys(NOTIFIERS_AGENT_ATTRS).reduce((obj, key) => {
					obj[NOTIFIERS_AGENT_ATTRS[key]] = agent[key] ? String(agent[key]) : '';
					return obj;
				}, { agent: true });
			} else {
				const requester = this.store.peekRecord('requester', shId);
				return Object.keys(NOTIFIERS_REQUESTERS_ATTRS).reduce((obj, key) => {
					obj[NOTIFIERS_REQUESTERS_ATTRS[key]] = requester[key] ? String(requester[key]) : '';
					return obj;
				}, { agent: false });
			}
		});
	}

	@action
	onNotifierTabChange(tab) {
		this.currentActiveTab = tab;
	}

	@action
	onCloseNotifiersDD() {
		const [agents, requesters] = this.pushSelectedNotifiers(this.initialAgents, this.initialRequesters);
		this.setNotifierOptions(agents, requesters);
	}

	@action
	onSearchNotifiers(term) {
		this.searchNotifiers.perform(term);
	}

	@action
	onChannelsChange(model, fieldName, value) {
		this.setNotifiersValidations(value.length === 0);
	}
}

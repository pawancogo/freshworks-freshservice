import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, computed } from '@ember/object';
import { task } from 'ember-concurrency';

import {
	EP_REPEAT_COUNT,
	NOTIFY_TOTAL_INTERVAL_HOURS,
	MAX_PATH_IN_EP_LEVEL,
	MAX_EP_LEVEL
} from 'freshservice/constants/admin/itom/escalation-policy-form';

export default class AdminItomOnCallSchedulesEPEscalationPathsComponent extends Component {
	epRepeatCount = EP_REPEAT_COUNT;
	notifyTotalInterval = NOTIFY_TOTAL_INTERVAL_HOURS;
	maxPathInEpLevel = MAX_PATH_IN_EP_LEVEL;

	@service intl;
	@service currentAccount;
	@service currentUser;
	@service agentsGroups;
	@service flashMessages;
	@service('oncall-schedule') oncallScheduleService;

	@tracked isUpdatePhModalOpen = false;

	get hasNoManageAbility() {
		return !this.currentUser.hasAbility('manage_schedules');
	}

	get showInvalidPhBanner() {
		return !!this.args.model.invalidPhUsers.length;
	}

	get podRegionName() {
		if (this.currentAccount.getPodRegion() === 'us')
			return this.currentAccount.getPodRegion();
		return 'all';
	}

	get isTotalCountExceeds() {
		return this.args.model.validations.attrs.totalInterval?.isInvalid;
	}

	@computed('args.{model.escalationPolicyPaths.@each.isValidationsValid,formScope.showErrorMessage}')
	get epLevelErrors() {
		return this.epLevels.map((epLevel) => {
			return epLevel.some((path) => !path.isValidationsValid) && this.args.formScope.showErrorMessage;
		});
	}

	get epLevels() {
		const epLevels = this.args.model.escalationPolicyPaths.reduce((acc, path) => {
				(acc[path.level - 1] || (acc[path.level - 1] = [])).push(path);
				return acc;
			}, []);
		epLevels.forEach((epLevel) => {
			epLevel.sort((path1, path2) => path1.position - path2.position);
		});
		return epLevels;
	}

	get isDeleteLevelDisabled() {
		return this.epLevels.length === 1;
	}

	get isAddLevelDisabled() {
		return this.epLevels.length === MAX_EP_LEVEL || this.hasNoManageAbility;
	}

	get repeatText() {
		const separator = '|';
		const str = this.intl.t('fs.oncall_schedule.ep.show.ep.repeat', {
			count: separator,
		});
		const strArr = str.split(separator);
		return { prefix: strArr[0], suffix: strArr[1] };
	}

	/**
	 * To update the phone number of invalid agents and updating the details
	 * in the shift model
	 */
	@(task(function* (payload) {
		const res = yield this.oncallScheduleService.saveContacts(payload);
		if (res?.users) {
			yield this.agentsGroups.fetchAgentsGroupsTask.perform();
			this.updateNotifiers(res.users);
			this.isUpdatePhModalOpen = false;
		} else if (res?.message) {
			this.flashMessages.danger(res.message);
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	saveAgentContact;

	updateNotifiers(users) {
		this.args.model.escalationPolicyPaths.forEach(ep => {
			ep.escalation_policy_path_notifiers?.forEach(notifierObj => {
				const user = users.find(user => user.data.id == notifierObj.notifier?.product_user_id);
				if (user) {
					notifierObj.notifier.phone = user.data.phone;
					notifierObj.notifier.mobile = user.data.mobile;
				}
			});
		});  
		this.args.model.stakeholders.notifiers?.forEach(notifier => {
			const user = users.find(user => user.data.id == notifier?.product_user_id);
			if (user) {
				notifier.phone = user.data.phone;
				notifier.mobile = user.data.mobile;
			}
		});
		/**
		 * Since phone number update is not part of model update, invalidPhUsers is not called in 
		 * escalation-policy model. Hence reinitiating stakeholder in order to call invalidPhUsers
		 * to show/hide invalid phone banner
		 */
		this.args.model.stakeholders.notifiers = [...this.args.model.stakeholders.notifiers];
	}

	@action
	onAddEpPath(epLevel, index) {
		const epPath = this.args.model.escalationPolicyPaths.createFragment({
			level: index + 1,
			position: epLevel.length + 1,
		});
		epPath.initiallyOpened = true;
	}

	@action
	onDeleteEpPath(epPath) {
		const epLevel = epPath.level;
		this.args.model.escalationPolicyPaths.removeObject(epPath);
		
		/**
		 * Recalculate the position value of each escalation path after deletion
		 */
		let index = 1;
		this.args.model.escalationPolicyPaths.forEach((escalationPath) => {
			if(epLevel === escalationPath.level) {
				escalationPath.position = index++;
			}
		});
		epPath.unloadRecord();
	}

	@action
	onAddLevel() {
		const epPath = this.args.model.escalationPolicyPaths.createFragment({
			level: this.epLevels.length + 1,
			position: 1,
		});
		epPath.initiallyOpened = true;
	}

	@action
	onDeleteLevel(epLevel, index) {
		const level = index + 1;
		const restEpList = this.args.model.escalationPolicyPaths.filter((path) => path.level !== level);
		restEpList.forEach((path) => {
			if (path.level > level) {
				path.level = path.level - 1;
			}
		});
		this.args.model.escalationPolicyPaths = restEpList;
		epLevel.forEach((epPath) => {
			epPath.unloadRecord();
		});
	}

	@action
	showUpdatePhModal(event) {
		if (event.target.classList.contains('update_contact_link')) {
			this.isUpdatePhModalOpen = true;
		}
	}

	@action
	updatePhoneNumber(users) {
		const updatedAgents = this.oncallScheduleService.getAgentsToUpdate(users);
		if (updatedAgents && updatedAgents.length) {
			this.saveAgentContact.perform({ users: updatedAgents });
		}
	}
}

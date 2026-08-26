import Component from '@glimmer/component';
import { set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { WIDGET_ID_BY_NAME, RESPONDERS } from 'freshservice/constants/widgets-sidebar/tickets/details';
import { URLS } from 'freshservice/constants/app-constants';
import TimeUtil from 'freshservice/utils/time-util';

export default class ModuleTicketsOncallDetailsWidgetComponent extends Component {

	@service intl;
	@service store;
  @service moment;
  @service agentsGroups; 
  @service flashMessages;
  @service currentAccount;
  @service currentUser;
  @service dateTimeFormats;
	@service tickets;
	@service('oncall-schedule') oncallScheduleService;
	
	@tracked ticketModel = this.args.model;
	@tracked acknowledgedAt;
	@tracked acknowledgedBy;
	@tracked isTicketAcknowledged;
	@tracked showTrialAlert = false;
	
	get oncallDetailsWidgetId() {
		return WIDGET_ID_BY_NAME[RESPONDERS];
	}

	get profileLink() {
		return this.intl.formatMessage(URLS.USER_PROFILE_URL, {user: this.ticketModel.acknowledgedById});
	}
	
	get isTrialAccount() {
    return this.currentAccount.subscription.account_in_trail;
  }
	
	get hideAckBtn() {
		return !this.ticketGroup?.ocsScheduleId && this.ticketModel.acknowledgedById === undefined && !this.ticketModel.additionalData?.groupNotifications?.length;
	}
	
	get disableAckBtn() {
		return !this.ticketModel.isActive || this.ticketModel.deleted || this.ticketModel.spam;
	}
	
	get ticketGroup() {
		return this.ticketModel.groupId ? this.store.peekRecord('group', this.ticketModel.groupId) : '';
	}
	
	@(task(function*() {
		yield this.ticketModel.acknowledgeTicket({}).then((resp) => {
			if(resp?.ticket) {
				this.store.pushPayload(resp);
				if(this.args.currentTabName === 'responders') {
					this.args.fetchResponders();
				}
				this.initDetails.perform();
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop()) acknowledgeTicket
	
	@(task(function* () {
		if(this.agentsGroups.isRunning) {
			yield this.agentsGroups.taskInstance;
		}
		if(!this.ticketModel.hasDirtyAttributes) {
			this.acknowledgedAt = this.timeFormat(this.ticketModel.acknowledgedAt);
			const agent = this.ticketModel.acknowledgedById ? this.store.peekRecord('agent', this.ticketModel.acknowledgedById) : '';
			set(this, 'ackByAvatarUrl', agent?.avatarUrl);
			this.acknowledgedBy = agent?.name;
			this.isTicketAcknowledged = !!this.ticketModel.acknowledgedById;
			if(this.ticketModel.isOncall && !this.isTicketAcknowledged && this.isTrialAccount && !this.showTrialAlert) {
				this.oncallScheduleService.getAccountMeta().then(response => {
					if(response?.account_meta) {
						this.showTrialAlert = response.account_meta.trial_limit_exceeded;
					}
        }).catch(() => {
          this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				});
			} else if((!this.ticketModel.isOncall || this.isTicketAcknowledged) && this.showTrialAlert) {
				this.showTrialAlert = false;
			}
		}
	}).drop()) initDetails;

	timeFormat(value) {
		const format = this.dateTimeFormats.getFormat['dateTimeWithoutSecsAt'];
		return value ? TimeUtil.formatDate(value, format, this.moment) : '';
	}
}

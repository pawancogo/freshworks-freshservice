import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { equal } from 'macro-decorators';
import TimeUtil from 'freshservice/utils/time-util';
import { action } from '@ember/object';
import { getOwner } from '@ember/application';
import { tracked } from '@glimmer/tracking';
import { CUSTOM_SOURCE_ICON, PORTAL_SOURCE_ID } from 'freshservice/constants/ticket';
import { TCPR_PRIORITY_MAPPING } from 'freshservice/constants/property';
import { computed } from '@ember/object';
import { FeedbackFeatureType } from 'freshservice/constants/freddy-feedback/freddy-feedback.enum';

export default class AppComponentsSubjectComponent extends Component {
	@service moment;
	@service intl;
	@service dateTimeFormats;
	@service flashMessages;
	@service router;
	@service currentUser;
	@service moduleFields;

	moduleName = this.args.module;
	sourceMapping = this.args.sourceMapping;
	translatedModule = this.intl.t(`fs.modules.${this.args.module}`);
	skillFeatureType = FeedbackFeatureType.SKILL_FEEDBACK;

	@tracked parentModelDetails = null;
	@tracked disableUnspamBtn = false;
	@tracked disableRestoreBtn = false;
	@tracked spamTooltipText = null;
	@tracked deletedTooltipText = null;

	@equal('args.module', 'ticket') displaySourceDetails;

	BADGE_TOOLTIP_TEXT = {
		"ticket": {
			"spam": {
				"enabled": this.intl.t('fs.tickets.details.report_not_spam'),
				"disabled": this.intl.t('fs.tickets.details.cant_restore_spam_tkt')
			},
			"deleted": {
				"enabled": this.intl.t('fs.tickets.details.restore_from_stash'),
				"disabled": this.intl.t('fs.tickets.details.cant_restore_deleted_tkt')
			}
		},
		"problem": {
			"deleted": {
				"enabled": this.intl.t('fs.problems.details.restore_from_trash')
			},
		},
		"change": {
			"deleted": {
				"enabled": this.intl.t('fs.changes.details.restore_from_trash')
			}
		},
		"release": {
			"deleted": {
				"enabled": this.intl.t('fs.changes.details.restore_from_trash')
			}
		}
	};

	constructor() {
			super(...arguments);

			if (this.isDeletedEntity || this.isSpamEntity) {
					this.spamTooltipText = this.getTooltipText(true, 'spam');
					this.deletedTooltipText = this.getTooltipText(true, 'deleted');

					// get parent ticket data for child tickets
					if (this.moduleName == "ticket" && this.args.parentModel) {
							this.setParentModelDetails();
					}
			}
	}

	get model() {
			return this.args.model;
	}

	get subject() {
			return this.args.subjectText || this.model.subject;
	}

	get requesterFieldName() {
		return 'requester';
	}

	@computed('moduleFields.moduleFieldsUpdated')
	get ticketSources() {
			return this.moduleFields.ticketSourceFieldValuesMap;
	}

	get requestedForName() {
			let requestedForUser = this.model.requestedFor;
			let requestedForUserName = "";
			if (requestedForUser) {
					requestedForUserName = this.model.requester.id === requestedForUser.id ? this.intl.t('fs.common.self') : requestedForUser.displayName;
			}
			return requestedForUserName;
	}

	get isRequestedForSelf() {
			return this.model.requester?.id === this.model.requestedFor?.id
	}

	get reportedTimeMessage() {
			let relativeDateText = TimeUtil.getRelativeDateFromNow(this.model.createdAt, this.moment);
			let absoluteDateText = TimeUtil.getAbsoluteDateTextWithoutSecs(this.model.createdAt, this.moment, this.dateTimeFormats);
			const reportedOnKey = this.args.reportedOnKey || 'fs.tickets.reported_on';
			let text = this.intl.t(reportedOnKey, {
					relativeDate: relativeDateText,
					absoluteDate: absoluteDateText });
			return text;
	}

	get sourceName() {
			return this.ticketSources.get(this.model.currentSource);
	}

	get displayPortalSourceText() {
		return this.model.currentSource === PORTAL_SOURCE_ID && this.model.sourcePortalName ? `: ${this.model.sourcePortalName}` : '';
	}

	get sourceIcon() {
			return this.sourceMapping?.[this.model.currentSource] ? this.sourceMapping[this.model.currentSource].icon : CUSTOM_SOURCE_ICON;
	}

	get isDeletedEntity() {
			return this.model.deleted;
	}

	get isSpamEntity() {
			return this.model.spam;
	}

	get truncateSubject() {
			return this.subject && this.subject.length > 255 ;
	}

	get moduleIconCustomClass() {
			let customClass= "";
			customClass = TCPR_PRIORITY_MAPPING[this.model.currentPriority]?.class;
			customClass = (this.isDeletedEntity || this.isSpamEntity) ? `${customClass} disabled` : customClass;
			return customClass;
	}

	get canViewContact() {
			return this.currentUser.hasAbility('view_contacts');
	}

	get canShowRequestForHoverCard() {
		if (this.args.hideRequestForHoverCard) {
			return false;
		}
		return !this.isRequestedForSelf && this.canViewContact;
	}

	// ** isEnabled - flag to chk whether user can restore deleted/spam'ed entity
	getTooltipText(isEnabled, badgeType) {
			let buttonState = isEnabled ? "enabled" : "disabled";
			return this.BADGE_TOOLTIP_TEXT[this.moduleName][badgeType]?.[buttonState] || '';
	}

	setParentModelDetails() {
			this.parentModelDetails = this.args.parentModel;
			this.disableUnspamBtn = this.parentModelDetails.spam;
			this.disableRestoreBtn = this.parentModelDetails.deleted;
			this.spamTooltipText = this.getTooltipText(!this.disableUnspamBtn, "spam");
			this.deletedTooltipText = this.getTooltipText(!this.disableRestoreBtn, "deleted");
	}

	@action
	restore() {
			this.model.restore()
			.then(() => {
					this.router.currentRouteName && getOwner(this).lookup(`route:${this.router.currentRouteName}`).refresh();
					this.flashMessages.success(this.intl.t('fs.tcpr_common.details.single_restore_success_message', { count: 1, module: this.translatedModule }));
				})
			.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}

	@action
	unspam() {
			this.model.markAsUnSpam().then(() => {
					this.router.currentRouteName && getOwner(this).lookup(`route:${this.router.currentRouteName}`).refresh();
				this.flashMessages.success(this.intl.t('fs.tickets.unspam_success_message', { count: 1, module: this.translatedModule }));
			})
			.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
	}
}

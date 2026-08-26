import Model, { attr, belongsTo } from '@ember-data/model';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { fragment } from 'ember-data-model-fragments/attributes';
import { ACTIVITY_TYPE_ICON_LABEL_MAPPING, ACTIVITY_STATE_STYLE_MAPPING, JOURNEY_ENTITY_STATUS_LABEL_MAPPING, JOURNEY_ENTITY_STATUS_MAP, ACTIVITY_STATUS_REASON_CODE_MAP as CODE_MAP } from 'freshservice/constants/module-journeys';
import { REQUESTER_FIELD_TRANSFORM_CONFIG } from 'freshservice/constants/fields';
import { URLS } from 'freshservice/constants/app-constants';

export default class JourneyRequestActivityModel extends Model {
  @tracked isSelected = false;
	@service() intl;

  // Basic Attributes
  @attr('number') displayId;
  @attr('string') type;
  @attr('string') title;
  @attr('string') status;
  @attr('string') state;
  @attr('boolean') isMandatory;
  @attr('number') groupId;

  @attr('iso-date') dueDate;
  @attr('date', { readOnly: true }) createdAt;
  @attr('date', { readOnly: true }) updatedAt;

  @fragment('fragments/journey-request/activity-data', {
    defaultValue: () => ({})
  }) data;
  @attr('raw', { defaultValue: () => {} }) comment;
  @attr('raw', { defaultValue: () => {} }) activityDetail;
  @attr('raw', { defaultValue: () => {} }) categoryConditions;
  @attr('raw', { defaultValue: () => {} }) dependency;
  @attr('raw', { defaultValue: () => { } }) journeyData;
  @attr('raw', { defaultValue: () => { } }) trigger;
  @attr('raw', { defaultValue: () => { } }) conditions;
  @attr('boolean') isFormDataChanged;	// this is used to enable the update form button once field values are changed

  // Nested Objects
  @belongsTo('user', { async: false }) assignee;
  @belongsTo('journey-request-phase', { async: false }) journeyRequestPhase;
  @attr('auto-complete', REQUESTER_FIELD_TRANSFORM_CONFIG) assigneeId;
  @attr('boolean', { defaultValue: false }) isReminderSent; // UI-only state

  // isAttachmentProcessing and inProgressAttachmentCount are used to disable the update form button while attachments are being processed
	@attr('number', { defaultValue: 0 }) inProgressAttachmentCount;
	get isAttachmentProcessing() {
		return this.inProgressAttachmentCount !== 0;
	}

  get statusLabel() {
    return JOURNEY_ENTITY_STATUS_LABEL_MAPPING(this.intl)[this.status];
  }

  get typeIconLabelInfo() {
	  return ACTIVITY_TYPE_ICON_LABEL_MAPPING(this.intl)[this.type];
  }

  get stateStyleInfo() {
    return ACTIVITY_STATE_STYLE_MAPPING(this.intl)[this.state] || { label: '--' };
  }

  get assigneeId() {
    return this.assignee?.id;
  }

  profileLink(userId) {
		return this.intl.formatMessage(URLS.USER_PROFILE_URL, {
			user: userId,
		});
	}

  /**
   * Returns the formatted comment info for the activity for skipped or failed activities
   * @returns {Object} The formatted comment info
   */
  get formattedCommentInfo() {
    if (this.status === JOURNEY_ENTITY_STATUS_MAP.skipped || this.status === JOURNEY_ENTITY_STATUS_MAP.failed) {
      const reason = this.comment?.reason;
      let attr = '', user = null;
      if (reason?.code === CODE_MAP.skipped_by_user) {
        user = reason?.meta?.user;
        let profileLink = user && this.profileLink(user?.id);
        attr = user ? `href="${profileLink}" class="bold" target="_blank" rel="noopener noreferrer"` : '';
      }
      
      return {
        isSkipped: this.status === JOURNEY_ENTITY_STATUS_MAP.skipped,
        isFailed: this.status === JOURNEY_ENTITY_STATUS_MAP.failed,
        message: reason?.message || '',
        user: user || '',
        code: reason?.code || '',
        isActivityConditionsNotMet: reason?.code === CODE_MAP.activity_conditions_not_met, // Spl case only where we show the configured conditions
        attr
      };
    }
    return null;
  }
}

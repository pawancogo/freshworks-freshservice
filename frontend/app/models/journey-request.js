import Model, { attr, belongsTo } from '@ember-data/model';
import { fragment } from 'ember-data-model-fragments/attributes';
import { inject as service } from '@ember/service';
import { REQUEST_STATUS_LABEL_MAPPING, REQUEST_STATUS_BADGE_MAPPING } from 'freshservice/constants/module-journeys';
import { memberAction } from 'ember-api-actions';
import { STATUS_NOT_SHOWN_IN_LIST } from 'freshservice/constants/module-journeys';
export default class JourneyRequestModel extends Model {
	@service() intl;

	@attr('number') journeyId;
	@attr('number') journeyConfigId;
	@attr('number') displayId;
	@attr('string') humanDisplayId;
	@attr('string') title;
	@attr('string') status;

	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;
	@attr('date', { readOnly: true }) endDate;

	@belongsTo('journey-type', { async: false }) journeyType;

	@attr('number') workspaceId;
	@belongsTo('workspace', { async: false }) workspace;
	@attr('number') ownerId;
	@attr('number') groupId;
	@belongsTo('group', { async: false }) group;
	@belongsTo('agent', { async: false }) owner;

	@belongsTo('user', { async: false }) requester;
	@belongsTo('user', { async: false }) requestedFor;

	// TODO: Remove default value
	@attr('boolean', { readOnly: true, defaultValue: true }) isEditable;

	@attr('raw') additionalInfo;

	@fragment('fragments/journey-request/initiator-data', {
		defaultValue: () => ({})
	}) initiatorData;

	get formId() {
		return this.additionalInfo?.service_form_id;
  }

	@attr('boolean') isFormDataChanged;	// this is used to enable the update initiator form button once field values are changed

  // isAttachmentProcessing and inProgressAttachmentCount are used to disable the update form button while attachments are being processed
	@attr('number', { defaultValue: 0 }) inProgressAttachmentCount;
	get isAttachmentProcessing() {
		return this.inProgressAttachmentCount !== 0;
	}

	get statusLabelInfo() {
		return {
			type: REQUEST_STATUS_BADGE_MAPPING[this.status],
			value: REQUEST_STATUS_LABEL_MAPPING[this.status]
		};
	}

	get journeyTypeName() {
		return this.journeyType.journeyTypeName;
	}

	updateProperties = memberAction({
		type: 'patch',
		before({value, sub_value}) {
			return { owner_id: sub_value, group_id: value };
		}
	})

	/**
	 * Needed for the user profile link in the Subject component
	 */
	get requesterId() {
		return Number(this.requester?.id);
	}

	get canSelect() {
		return !STATUS_NOT_SHOWN_IN_LIST.includes(this.status);
	}

	// This is used to display the status text in the associations card
	get statusText() {
		return this.intl.t(this.statusLabelInfo.value);
	}
}

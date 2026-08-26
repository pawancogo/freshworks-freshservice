import Fragment from 'ember-data-model-fragments/fragment';
import { attr } from '@ember-data/model';
import { fragment } from 'ember-data-model-fragments/attributes';

export default class ActivityData extends Fragment {

  @attr('string') title;
  @attr('number') displayId;
  @attr('string') humanDisplayId;
  @attr('raw', { defaultValue: () => { } }) assignee;
  @attr('raw', { defaultValue: () => { } }) requester;
  @attr('raw', { defaultValue: () => { } }) requestedFor;
  @attr('raw', { defaultValue: () => { } }) responder;
  @attr('raw', { defaultValue: () => { } }) group;
  @attr('string') description;
  @attr('boolean') deleted;

  @attr('string') emailFrom;
  @attr('raw') emailTo;
  @attr('raw') emailCc;
  @attr('string') emailSubject;
  @attr('string') emailBody;
  @attr('raw', { defaultValue: () => [] }) emailAttachments;

  @attr('string') formId;
  @attr('string') status;

  @fragment('fragments/journey-request/activity-form-data', {
    defaultValue: () => ({})
  }) formData;
}

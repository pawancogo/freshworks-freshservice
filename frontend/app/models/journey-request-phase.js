import Model, { attr } from '@ember-data/model';
import { PHASE_STATUS_STYLE_MAPPING } from 'freshservice/constants/module-journeys';

export default class JourneyRequestPhaseModel extends Model {
  @attr('number') displayId;
  @attr('string') title;
  @attr('string') status;
  @attr('string') type;
  @attr('number') position;
  @attr('string') dependency;
  @attr('raw', { defaultValue: () => {} }) comment;
  @attr('raw', { defaultValue: () => {} }) trigger;
  @attr('raw', { defaultValue: () => {} }) conditions;

  @attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;

  get phaseStyleInfo() {
    return PHASE_STATUS_STYLE_MAPPING[this.status];
  }
}
import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { JOURNEY_ENTITY_STATUS_MAP, JOURNEY_REQUEST_PHASE_CODE_MAP as CODE_MAP } from 'freshservice/constants/module-journeys';
export default class PhaseTitleTooltipComponent extends Component {
  @service intl;
  @service store;
  @service exceptionHandler;
	@tracked phaseDetails;

  constructor() {
    super(...arguments);
    this.loadPhaseDetails.perform(this.args.phaseId);
  }

  get isSkippedPhase() {
    return this.phaseDetails?.status === JOURNEY_ENTITY_STATUS_MAP.skipped;
  }

  // Show the conditions if the phase is skipped and the reason is phase_conditions_not_met
  // Otherwise, show the conditions if the phase is not skipped
  get showConditions() {
    return !this.isSkippedPhase || this.formattedCommentInfo.isPhaseConditionsNotMet;
  }

  get formattedCommentInfo() {
    if (this.isSkippedPhase) {
      const reason = this.phaseDetails?.comment?.reason;
      return {
        message: reason?.message || '',
        code: reason?.code || '',
        isPhaseConditionsNotMet: reason?.code === CODE_MAP.phase_conditions_not_met, // Spl case only where we show the configured conditions
      }
    }
    return null;
  }

	get formatPhaseTriggerInfo() {
		const triggerInfo = this.phaseDetails?.trigger;
    if (triggerInfo) {
      switch(triggerInfo?.event_type) {
        case 'TIME_BASED_TRIGGER':
          return this.intl.t('fs.journeys.journey_requests.phase_trigger_info.time_based_trigger', {
            days: triggerInfo.time_value?.days,
            operator: triggerInfo.time_value?.operator,
            field_label: triggerInfo.time_value?.field_label,
            time: triggerInfo.time_value?.time,
          });
        case 'PHASE_COMPLETION':
          return this.intl.t('fs.journeys.journey_requests.phase_trigger_info.phase_completion', {
            phase_name: triggerInfo.phase_title,
          });
        case 'JOURNEY_BEGINS':
          return this.intl.t('fs.journeys.journey_requests.phase_trigger_info.journey_begins');
      }
    }
		return '';
	}

  @action
  onPhaseChange() {
    if (this.args.phaseId) {
      this.loadPhaseDetails.perform(this.args.phaseId);
    }
  }

  @(task(function* (phaseId) {
		try {
        const response = yield this.store.findRecord('journey-request-phase', phaseId, {
          adapterOptions: {
            journeyRequestId: this.args.journeyRequestId,
          },
          reload: true,
        });
			this.phaseDetails = response;
		} catch (err) {
			this.exceptionHandler.handleException(err);
		}
	}).drop()) loadPhaseDetails;
}

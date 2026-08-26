import Component from '@glimmer/component';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';

export default class JourneyRequestEmptyStateComponent extends Component {
  @service intl;

  @reads('args.moduleConfig.emptyStateImageUrl') emptyStateImageUrl
  @reads('args.moduleConfig.viewRoute') viewRoute
  @reads('args.moduleConfig.allEntityView') allView
  @reads('args.moduleConfig.legacyNewPageUrl') legacyNewPageUrl
  @reads('args.moduleConfig.newEntityTranslationKey') newEntityTranslationKey

  get emptyStateMessage() {
    return this.intl.t(`fs.journeys.journey_requests.empty_state.${this.emptyKeyName}`);
  }

  get emptyKeyName() {
    if(this.args.isFilterApplied) {
      return 'filter_applied';
    }
    if (this.args.isAllView) {
      return 'all_view';
    }
    return 'current_view';
  }

}
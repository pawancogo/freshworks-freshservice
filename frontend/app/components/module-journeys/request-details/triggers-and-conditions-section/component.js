import Component from '@glimmer/component';
import { reads } from "macro-decorators";
import { inject as service } from '@ember/service';

const CONDITIONS_MAP = {
  'FORM': { typeKey: 'fs.journeys.journey_requests.field_value', titleKey: 'field_label' },
  'OUTCOME': { typeKey: 'fs.journeys.journey_requests.activity_outcome', titleKey: 'activity_name' },
  'ACTIVITY': { typeKey: 'fs.journeys.journey_requests.activity_headers.activity', titleKey: 'activity_title' },
  'PHASE': { typeKey: 'fs.journeys.journey_requests.activity_headers.phase', titleKey: 'phase_title' }
}

export default class TriggersAndConditionsSectionComponent extends Component {
  @service intl;

  @reads('args.trigger') trigger;
  @reads('args.conditions') conditions;

  get conditionsData() {
    return this.conditions?.map(condition => ({
      ...condition,
      type: this.getConditionType(condition),
      title: this.getConditionTitle(condition),
      operator: this.getOperator(condition),
      isValueArray: Array.isArray(condition.value)
    }));
  }

  getOperator(condition) {
    try {
      const operator = this.intl.t(`fs.common.operators.${condition.operator}`);
      if (condition.type === 'FORM' || condition.type === 'OUTCOME') {
        return operator;
      } else {
        return `${condition.key} ${operator}`;
      }
    } catch (error) {
      console.error(`Operator ${condition.operator} not found in translations`);
      return condition.operator;
    }
  }

  getConditionType(condition) {
    const typeKey = CONDITIONS_MAP[condition.type]?.typeKey;
    return this.intl.t(typeKey);
  }

  getConditionTitle(condition) {
    const titleKey = CONDITIONS_MAP[condition.type]?.titleKey;
    return condition[titleKey];
  }

}

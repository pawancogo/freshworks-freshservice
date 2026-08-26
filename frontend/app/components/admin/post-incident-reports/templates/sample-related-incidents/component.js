import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { alias } from 'macro-decorators';
import translatePaths from 'freshservice/utils/translate-path-value';
import { SAMPLE_RELATED_INCIDENTS } from 'freshservice/constants/admin/post-incident-reports/templates';

/**
 * SampleRelatedIncidents component is needed to show the sample related incident section
 * inside post incident report template form page with toggle show/hide the section in
 * post incident report creation page.
 */
export default class PostIncidentReportTemplateSampleRelatedIncidents extends Component {
  sampleRelatedIncidents = SAMPLE_RELATED_INCIDENTS;

  @alias('args.value') canShowRelatedIncident;

  @service intl;

  constructor() {
    super(...arguments);
    this.sampleRelatedIncidents = translatePaths(SAMPLE_RELATED_INCIDENTS, this.intl);

    const date = new Date();
    date.setHours(date.getHours() - 1);

    this.sampleRelatedIncidents = this.sampleRelatedIncidents.map(incident => {
      return {
        ...incident,
        createdAt: date.toISOString()
      }
    });
  }

  /**
   * This action will get called whenever we toggle on/off the related incident section
   * @param {Boolean} value 
   */
  @action
  onToggleChange(value) {
    this.args.onToggleRelatedIncident?.(value);
  }

  /**
   * In order to not do anything when we click the incident subject in the list item
   * we have passed empty method to handle it
   */
  @action
  onSuggestionLinkClick() {}
}
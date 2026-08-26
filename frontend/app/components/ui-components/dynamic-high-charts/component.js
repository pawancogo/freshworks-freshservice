/* eslint-disable ember/no-observers */

import { observer } from '@ember/object';
import EmberHighChartsComponent from 'ember-highcharts/components/high-charts';
import { run } from '@ember/runloop';

export default EmberHighChartsComponent.extend({
  /*
    The below code is suggested by ember-highcharts - https://github.com/ahmadsoe/ember-highcharts#overriding-chart-redrawing
    Need to use observer as update method present in highchart legacy needs to be called to refresh the chart on conifg change
  */
  contentDidChange: observer('content.@each.isLoaded', function() {
    var chart = this.get('chart');

    chart.update(this.chartOptions, true);
  }),

  /*
    The below code is to pass the highchart object to the parent component to use highchart member functions
  */
  didRender() {
    this._super(...arguments);

    if(this.getChartObject)
      run.next(() => {
        this.getChartObject(this.get('chart'));
      });
  }

});

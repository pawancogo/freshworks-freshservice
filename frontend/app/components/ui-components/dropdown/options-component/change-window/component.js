import optionsComponent from 'ember-power-select/components/power-select/options';
import { inject as service } from '@ember/service';

export default optionsComponent.extend({
    dateTimeFormats: service('date-time-formats'),

    get dateFormat() {
        return this.dateTimeFormats.getFormat['dateTimeAsNumbersWithDash'];
    }
});

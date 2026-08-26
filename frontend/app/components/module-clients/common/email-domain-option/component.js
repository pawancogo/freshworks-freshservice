import optionsComponent from 'ember-power-select/components/power-select/options';
import { computed } from '@ember/object';

export default optionsComponent.extend({
  firstOptionValue: computed('options.[]', function () {
    let firstOption = this.options?.[0];
    return firstOption ? firstOption['__value__'] : null;
  }),
});
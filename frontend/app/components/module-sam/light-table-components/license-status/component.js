import Component from '@ember/component';
import { computed } from '@ember/object';
import { contractStatusMap } from 'freshservice/constants/sam/sam-constants';

export default Component.extend({
  status: computed(function() {
    if(this.value) {
      return this.get('intl').t(contractStatusMap[this.value].value);
    } else {
      return null;
    }
  }),
});

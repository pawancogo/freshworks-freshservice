import Component from '@ember/component';
import { computed } from '@ember/object';
import { licenseTypeMap } from 'freshservice/constants/sam/sam-constants';

export default Component.extend({
  licenseType: computed(function() {
    if(this.value) {
      return this.get('intl').t(licenseTypeMap[this.value].value);
    } else {
      return null;
    }
  })
});

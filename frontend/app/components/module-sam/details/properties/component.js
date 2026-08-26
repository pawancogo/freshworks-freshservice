import Component from '@ember/component';
import { inject as service } from '@ember/service';
import { computed, get } from '@ember/object';
import translatePaths from 'freshservice/utils/translate-path-value';

import { PROPERTY_FIELDS, SOFTWARE_TYPES, PLAIN_FIELD_TYPES } from 'freshservice/constants/sam/sam-constants';

export default Component.extend({
	intl: service(),
  store: service(),

  propertyFields: computed(function() {
		translatePaths(PROPERTY_FIELDS, this.intl);
    return PROPERTY_FIELDS;
  }),
  appFields: computed(function(){
    return this.store.peekAll('application-field');
  }),
  plainTextFields: computed(function() {
    return PLAIN_FIELD_TYPES;
  }),
  applicationType: computed('model.applicationType', function() {
    return this.model
      ? this.get('intl').t(SOFTWARE_TYPES[this.model.applicationType])
      : '';
  }),
  manufacturerUrl: computed('model.publisherId', function() {
    return `/itil/vendors/${get(this, 'model.publisherId')}`;
  })

});

import DS from 'ember-data';
import { inject as service } from '@ember/service';
import { buildValidations } from 'ember-cp-validations';
import { fragment } from 'ember-data-model-fragments/attributes';

const { Model } = DS;

const Validations = buildValidations({
});

export default Model.extend(Validations, {
  intl: service(),


  customField: fragment('fragments/application-sr/custom-field', {
    defaultValue() {
      return {
      }
    }
	})

});

import { attr, belongsTo } from '@ember-data/model';
import Department from 'freshservice/models/department';
import { fragment } from 'ember-data-model-fragments/attributes';

export default class MSPDepartment extends Department {
  @attr('string', { readOnly: true }) headUserEmail;
  @attr('string', { readOnly: true }) primeUserEmail;
  
  @belongsTo('workspace', { async: false }) client;

  @fragment('fragments/department/custom-field', {
		defaultValue() {
			return {};
		}
	}) customFields;
}
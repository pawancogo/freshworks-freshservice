import FormField from 'freshservice/models/form-field';
import { attr } from '@ember-data/model';

export default class ChangeFormFieldModel extends FormField {
  
	// To allow non-agent search in requester field in change form
	@attr("boolean") populateUsers;
	@attr("boolean") hint;
}

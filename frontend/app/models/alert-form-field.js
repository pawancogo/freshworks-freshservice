import { attr } from '@ember-data/model';
import FormField from 'freshservice/models/form-field';

export default class AlertFormFieldModel extends FormField {
	@attr('boolean') custom;
	@attr('boolean') visible;
	@attr('number') type;
}

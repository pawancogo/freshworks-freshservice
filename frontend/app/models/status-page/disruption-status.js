import Model, { attr } from '@ember-data/model';
import { buildValidations } from 'ember-cp-validations';
import { STATUS_PAGE_APP_VALIDATIONS } from 'freshservice/utils/modules/status-page/validations';

const Validations = buildValidations({
	name: [
		STATUS_PAGE_APP_VALIDATIONS.PRESENCE(),
		STATUS_PAGE_APP_VALIDATIONS.MAX_LENGTH(90)
	],
	color: [
		STATUS_PAGE_APP_VALIDATIONS.PRESENCE(),
		STATUS_PAGE_APP_VALIDATIONS.COLOR()
	],
});
export default class StatusPageDisruptionStatusModel extends Model.extend(Validations) {
	@attr('string', { defaultValue: '' }) name;
	@attr('string', { defaultValue: '#000000' }) color;
	@attr('string') type;
	@attr('number') position;
}
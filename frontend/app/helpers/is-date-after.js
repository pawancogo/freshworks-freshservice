import Helper from '@ember/component/helper';
import moment from 'moment';

export default class IsDateAfter extends Helper {

	compute(params) {
		return moment(params[0]).isAfter(params[1]);
	}
}
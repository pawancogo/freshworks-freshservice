import Helper from '@ember/component/helper';
import { inject as service } from '@ember/service';

export default class Hasfeature extends Helper {
	@service currentAccount;

	compute(params) {
		return params.filter(Boolean).length ?
			this.currentAccount.hasFeature(params[0]) :
			false;
	}
}

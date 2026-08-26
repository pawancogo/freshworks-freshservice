import Helper from '@ember/component/helper';
import { inject as service } from '@ember/service';

export default class HasTempFeature extends Helper {
	@service currentAccount;

	compute(params) {
		return params.filter(Boolean).length ?
			this.currentAccount.hasTempFeature(params[0]) :
			false;
	}
}

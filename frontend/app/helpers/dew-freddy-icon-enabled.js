import Helper from '@ember/component/helper';
import { inject as service } from '@ember/service';

export default class DewFreddyIconEnabled extends Helper {
	@service currentAccount;

	compute() {
		return this.currentAccount.dewFreddyIconEnabled;
	}
}

import Helper from '@ember/component/helper';
import { inject as service } from '@ember/service';

export default class IsMultiWorkspaceMode extends Helper {
	@service currentAccount;

	compute() {
		return this.currentAccount.isMultiWorkspaceMode;
	}
}

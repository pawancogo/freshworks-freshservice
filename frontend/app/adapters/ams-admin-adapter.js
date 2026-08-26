import ApplicationAdapter from './application';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed } from '@ember/object';
import { inject as service } from '@ember/service';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { AMS_NAMESPACE} from 'freshservice/constants/ams/common';

export default class AmsAdminAdapter extends ApplicationAdapter {

	@service currentAccount;

  // TODO: Later this can be revisited to take workspace id from cookies rather than depending on the window location.
	get host() {
    return `${this.baseHost}/${AMS_NAMESPACE}${this.wsPrefix ? '/' + this.wsPrefix : this.wsPrefix}`;
	}

  // TODO: Remove this once the /ws/:id URL BUG in Ember pages is fixed.
  @computed('baseHost')
  get hostWithoutWsPrefix() {
    return `${this.baseHost}/${AMS_NAMESPACE}`;
  }

  @computed
  get wsPrefix() {
    return workspaceUrlPrefix(true);
  }

	@computed
	get baseHost() {
		return super.host;
	}

}

import Component from '@glimmer/component';
import { action } from '@ember/object';

import { inject as service } from '@ember/service';

export default class ModuleItilCommonEmberTableComponentsSubjectTextComponent extends Component {
  @service currentUser;

  get isCompactView() {
		return this.currentUser.preferences[this.args.moduleUiPref] === "compact";
	}
}

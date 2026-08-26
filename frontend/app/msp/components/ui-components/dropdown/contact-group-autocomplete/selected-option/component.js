import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';

import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class ContactsGroupAutocompleteSelectedOptionComponent extends Component {
	@reads('args.option') option;

	@service store;

	get workspace() {
		if(this.option.workspace_id) {
			return this.store.peekRecord('workspace', this.option.workspace_id);
		}
		return this.option.workspace;
	}
	get isGlobalWorkspace() {
		return +this.workspace?.id === GLOBAL_WORKSPACE_DISPLAY_ID;
	}
}

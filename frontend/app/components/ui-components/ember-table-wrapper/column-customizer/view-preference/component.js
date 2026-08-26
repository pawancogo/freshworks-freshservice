import Component from '@glimmer/component';

import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { underscore } from '@ember/string';

import { COLUMN_CUSTOMIZER } from 'freshservice/constants/module-view';

export default class UiComponentsEmberTableWrapperColumnCustomizerViewPreferenceComponent extends Component {
	config = this.args.config;

	tableTypes = COLUMN_CUSTOMIZER.TABLE_VIEW_TYPES;
	defaultView = COLUMN_CUSTOMIZER.TABLE_VIEW_TYPES.table;

	@service currentUser;

	// table view preference consumed from current user
	@tracked viewPreference = this.currentUser.getPreferredTableView(underscore(this.config.module)) || this.defaultView;

	@action
	setViewPreference(view) {
		this.viewPreference = view;
		this.args.setViewPreference(view);
	}
}

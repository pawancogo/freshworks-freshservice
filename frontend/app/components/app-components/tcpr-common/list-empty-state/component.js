import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { pluralize } from 'ember-inflector';

export default class AppComponentsTcprCommonListEmptyStateComponent extends Component {
	@service intl;

	moduleConfig = this.args.moduleConfig;
	modulePlural = pluralize(this.moduleConfig.module);
	module = this.moduleConfig.module;

	get showCreateEntityEmptyState() {
		return this.args.selectedView?.id === this.moduleConfig?.allEntityView;
	}

	get showGotoAllEntitiesEmptyState() {
		return this.args.selectedView?.id === this.moduleConfig?.newAndMyOpenEntityView;
	}

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

}
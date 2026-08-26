import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { reads } from 'macro-decorators';

export default class EmberTableWrapperComponent extends Component {
	@reads('args.wrapperClass', 'ember-table-wrapper') wrapperClass;
	@reads('args.id') id;

	@tracked selectedRows = A([]);
	@tracked resetSelection = false;

	get loadingClass() {
		return this.args?.addLoadingClassWhen ? 'is-loading' : '';
	}

	@action rowSelectionCallback(selectedRows) {
		this.selectedRows = selectedRows;
		this.resetSelection = false;

		this.args.rowSelectionCallback?.(selectedRows); // in case parent component needs
	}

	@action resetSelectionCallback() {
		this.selectedRows = A([]);
		this.resetSelection = true;
	}
}

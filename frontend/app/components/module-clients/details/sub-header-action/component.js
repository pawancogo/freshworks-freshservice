import Component from '@glimmer/component';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { inject as service } from '@ember/service';

export default class SubHeaderAction extends Component {
  @service router;
  @reads('router.currentRoute.queryParams') routerQueryParams;

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	@action
  scrollToView() {
    // Scroll the element into view
    document.body.scrollTo({top:0});
  }

  @action
  deleteCallback(rowData) {
    this.args.deleteCallback(rowData)
    this.router.transitionTo({queryParams: {...this.routerQueryParams, selected_item: null } });
  }
}

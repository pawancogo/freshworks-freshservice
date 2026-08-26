import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { ACTIVITY_FILTER_CONFIG } from 'freshservice/constants/module-journeys';
import { reads } from 'macro-decorators';

class activityFilterView {
	id = 1;
	@tracked queryHash = [];
	changedAttributes = () =>  { return {} }
}

export default class ActivityFilterComponent extends Component {
  @service intl;
  @service currentAccount;
  @service currentUser;

  @tracked moduleConfig;
  @tracked selectedView;

  @reads('args.filterQueryHash') filterQueryHash;

  constructor() {
    super(...arguments);
    this.initializeFilter();
    if (this.filterQueryHash) {
      this.setViewQueryHash();
    }
  }

  initializeFilter() {
    this.moduleConfig = ACTIVITY_FILTER_CONFIG;
    this.selectedView = new activityFilterView();
  }

  @action
  setViewQueryHash() {
    if (this.filterQueryHash) {
      this.selectedView.queryHash = this.filterQueryHash;
      this.selectedView.changedAttributes = () => { return { queryHash: this.filterQueryHash } }
    }
  }

  @action
	applyQueries(queryHash) {
    this.args.applyFilter(queryHash);
	}

  @action
  discardCallback() {
		this.selectedView.queryHash = [];
    this.selectedView.changedAttributes = () =>  { return {} }; // To remove the clear filter icon
    this.args.applyFilter([]);
  }
}

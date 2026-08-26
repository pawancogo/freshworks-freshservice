import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import InfinityModel from 'ember-infinity/lib/infinity-model';

const ExtendedInfinityModel = InfinityModel.extend({
	canLoadMore: true,
	afterInfinityModel(data) {
		this.canLoadMore = !!data?.meta?.next;
	},
});
export default class UiComponentsTimelineListComponent extends Component {
	@service infinity;
	@reads('args.modelName') modelName;
	@reads('args.queryParams') queryParam;

	@tracked options = [];

	get latestTimelineItemColor() {
		return this.args.latestTimelineItemColor ||
        'var(--color-fill-semantic-warning-mild)';
	}

	@task(function* () {
		this.options = yield this.infinity.model(
			this.modelName,
			this.queryParam,
			ExtendedInfinityModel
		);
		this.args.onDataReceived?.(this.options);
	})
	loadData;

	constructor() {
		super(...arguments);
		this.loadData.perform();
	}

	@action
	loadMore(config) {
		config.canLoadMore && this.infinity.infinityLoad(config);
	}
}

import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';
import { next } from '@ember/runloop';
import InfinityModel from 'ember-infinity/lib/infinity-model';

export const ExtendedInfinityModel = InfinityModel.extend({
	_requestCount: 0,
	isBirectional: true,
	buildParams() {
		++this._requestCount;
		let params = this._super(...arguments);
		if (this._requestCount === 1 && params.version_id) { //opening copied url 
			delete params.page;
		} else {
			delete params.version_id;
		}
		return params;
	},
	groupVersions() {
		let currentVersions = A(this.toArray());
		let loadedVersionIds = currentVersions.mapBy('id');
		// Set parentVersion for versions that have a published version
		// and childVersions for versions that are published
		currentVersions.forEach(version => {
			const publishedVersionId = version.publishedVersion?.get('id');
			if (publishedVersionId) {
				if (loadedVersionIds.includes(publishedVersionId)) {
					let parentVersion = currentVersions.findBy('id', publishedVersionId);
					if (parentVersion?.get('id')) {
						version.set('parentVersion', parentVersion);
					}
				}
			} else {
				version.set('childVersions', A(currentVersions.filter(ver =>
					ver.publishedVersion?.get('id') === version.id
				)).sortBy('createdAt').reverse());
			}
		})
	},
	afterInfinityModel() {
		next(() => this.groupVersions());
	}
});

export default class ArticleVersionsListComponent extends Component {

	@tracked page = 1;
	@tracked articleVersions = [];
	@tracked totalCount = null;
	@tracked totalPages = null;
	@tracked currentVersionId = null;

	@service store;
	@service infinity;
	@service router;

	get article() {
		return this.args.article;
	}

	get toggleRestoreModal() {
		return this.args.toggleRestoreModal;
	}

	get isLoading() {
		return this.loadVersions.isRunning;
	}

	get params() {
		return {
			adapterOptions: {
				articleId: this.article.id
			},
			version_id: this.currentVersionId,
			per_page: 30,
			pageParam: 'page',
			totalPagesParam: 'meta.total_pages'
		};
	}

	get showPrevPageLoader() {
		return Boolean((this.articleVersions.canLoadPrevPage && this.articleVersions.length));
	}

	get showNextPageLoader() {
		return this.articleVersions && !this.isLastPage;
	}

	get isLastPage() {
		return this.articleVersions.currentPage === this.totalPages;
	}

	constructor() {
		super(...arguments);
		this.currentVersionId = this.router.currentRoute.queryParams.version_id;
		this.loadVersions.perform().then(() => {
			this.scrollToCurrentVersion();
		});
	}

	scrollToCurrentVersion() {
		next(() => {
			const versionElement = document.querySelector(`[data-test-id="version-${this.currentVersionId}"]`);
			versionElement?.scrollIntoView({
				behavior: 'smooth',
				block: 'center'
			});
		});
	}

	@task(function* () {
		this.articleVersions = yield this.infinity.model('article-version', this.params, ExtendedInfinityModel).catch((e) => console.error(e));
		this.page = this.articleVersions.meta.current_page;
		this.articleVersions.setProperties({
			currentPage: this.page,
			leastKnownPage: this.page,
			lastKnownPage: this.page,
			canLoadPrevPage: this.page > 1,
			firstPage: this.page,
		});
		this.totalCount = this.articleVersions.meta.total_entries;
		this.totalPages = this.articleVersions.meta.total_pages;
	}).enqueue() loadVersions;

	@action
	setCurrentVersion(version) {
		this.args.setCurrentVersion.perform(version);
	}

	@action
	reloadComponent() {
		//this logic is to reload the component when a previous article version is restored and verision_id params becomes null
		if (!this.args.currentVersionId) {
			this.store.unloadAll('article-version');
			this.loadVersions.perform();
		}
	}

	willDestroy() {
		this.loadVersions.cancelAll();
		super.willDestroy(...arguments);
		this.store.unloadAll('article-version');
	}
}

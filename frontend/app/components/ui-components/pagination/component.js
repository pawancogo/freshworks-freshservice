import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { A } from '@ember/array';

import { isEmpty } from '@ember/utils';

const COUNT_PER_PAGE = [10, 20, 30, 40, 50];
const DEFAULT_PAGE = 1;
const DEFAULT_PER_PAGE = 30;

export default class UiComponentsPaginationComponent extends Component {

	@service intl;
	@service currentUser;
	@service currentAccount;

	@reads('args.count', 0) count;
	@reads('currentUser.isRtl') isRtl;
	@reads('args.page', DEFAULT_PAGE) page;
	@reads('args.hideMany', true) hideMany;
	@reads('args.isLoading', false) isLoading;
	@reads('args.showLegend', true) showLegend;
	@reads('args.maxPageLimit', 10) maxPageLimit;
	@reads('args.surroundCount', 5) surroundCount;
	@reads('args.perPage', DEFAULT_PER_PAGE) perPage;
	@reads('args.pageBasedType', false) pageBasedType;
	@reads('args.ignoreMaxPageLimit', true) ignoreMaxPageLimit;
	@reads('args.showPaginationDetails', false) showPaginationDetails;
	@reads('args.customPerPageCounts', A([])) customPerPageCounts;
	@reads('args.module') moduleName;
	@reads('args.showPageNavDropdown', false) showPageNavDropdown;

	get paginationClassName() {
		const className = 'ember-pagination';

		if (this.args.paginationClass) {
			return this.args.paginationClass;
		}
		if (this.args.classNameSuffix) {
			return `${className}-${this.args.classNameSuffix}`;
		}
		return className;
	}

	get totalAvailablePages() {
		return Math.ceil(this.count / this.perPage);
	}

	get isModernPage() {
		// Check window.mode first, fallback to body class if undefined (common in modals)
		return window.mode === 'modern-ui' || 
			(window.mode === undefined && document.body?.classList.contains('modern-ui'));
	}

	get countPerPage() {
		if (!isEmpty(this.customPerPageCounts)) {
			return this.customPerPageCounts;
		}
		let itemsCount =  Math.ceil(this.count/10);
		return COUNT_PER_PAGE.slice(0,itemsCount);
	}

	// Providing the isTotalRecordLimitExceeded argument; in certain scenarios, ticket counts may be restricted to 10000. In the case of top mini-pagination, the original count will be displayed instead of the limited count.
	get totalCount() {
		return this.args.isTotalRecordLimitExceeded ? this.args.actualTotalRecordCount : this.count;
	}

	get totalPages() {
		return this.ignoreMaxPageLimit
			? this.totalAvailablePages
			: Math.min(this.maxPageLimit, this.totalAvailablePages);
	}

	get isRightDisable() {
		return this.page >= this.totalPages || this.isLoading;
	}

	get isLeftDisable() {
		return this.totalPages === 0 || this.page <= 1 || this.isLoading;
	}

	// single page or multi page ?
	get canShowPageNavigation() {
		return this.count > this.perPage;
	}

	get visiblePages() {
		if (this.pageBasedType) {
			const totalPages = this.totalPages;
			const surroundCount = this.surroundCount;
			let page = this.page;

			// For safer side, we will enforce the default state if the page passed as undefined value.
			// To prevent the Error.
			page = page == undefined ? DEFAULT_PAGE : page;

			let pageFrom = page - surroundCount;
			let pageTo = page + surroundCount;

			if (pageTo > totalPages) {
				pageFrom -= pageTo - totalPages;
				pageTo = totalPages;
			}

			if (pageFrom < 1) {
				pageTo += 1 - pageFrom;
				pageFrom = 1;
				pageTo = pageTo > totalPages ? totalPages : pageTo;
			}

			let pages = Array.apply(null, Array(pageTo - pageFrom + 1)).map(
				(val, i) => i + pageFrom
			);

			pageFrom > 2 && pages.unshift('g');

			pageFrom != 1 && pages.unshift(1);

			pageTo < totalPages - 1 && pages.push('g');

			totalPages != pageTo && pages.push(totalPages);

			return pages;
		} else {
			return A([]);
		}
	}

	get to() {
		const page = this.page;
		const perPage = this.perPage;
		const count = this.count;
		let to = 0;

		if (!isEmpty(page) && !isEmpty(perPage) && !isEmpty(count)) {
			to = Math.min(page * perPage, count);
		}
		return to;
	}

	get from() {
		const count = this.count;
		const to = this.to;
		const perPage = this.perPage;
		const totalPages = this.totalPages;
		const page = this.page;
		let from = 0;

		if (!isEmpty(to) && !isEmpty(perPage) && !isEmpty(count)) {
			if (page < totalPages) {
				from = to - perPage + 1;
			} else if (totalPages == 0) {
				from = 0;
			} else if (count < perPage) {
				from = 1;
			} else {
				from = page * perPage - perPage + 1;
			}
		}
		return from;
	}

	get pageLimitedExceededTooltipMessage() {
		return this.moduleName ? this.intl.t(`fs.errors.${this.moduleName}_page_limit_exceeded_tooltip`) : '';
	}

	get isPageNavDropdowDisabled() {
		return this.totalAvailablePages <= 1;
	}

	@action setPerPage(updatedPerPage) {
		this.args?.onPerPageChange?.(updatedPerPage);
	}

	@action setPage(page) {
		this.args?.onPageChange?.(page, 'current');
	}

	@action previous() {
		if (this.page > 1) {
			this.setPage(parseInt(this.page) - 1, 'prev');
		}
	}

	@action next() {
		if (this.page < this.totalPages) {
			this.setPage(parseInt(this.page) + 1, 'next');
		}
	}

	@action
	onPageDropdownChange(page, dropdown) {
		dropdown.actions.close();
		if(page !== this.page) {
			this.setPage(parseInt(page));
		}
	}
}

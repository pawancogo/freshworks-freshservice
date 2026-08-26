import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';
import { task } from 'ember-concurrency';
import { SUPPORT_ARTICLE_LINKS }from 'freshservice/constants/admin/itom/oncall-schedules';

const PER_PAGE_COUNT_OPTIONS = [10, 20, 30];
const MAX_PER_PAGE_COUNT = 30;

export default class OncallSchedulesComponent extends Component {

	learnMoreHref = SUPPORT_ARTICLE_LINKS.LEARN_MORE;

	@service store;
	@service flashMessages;
	@service intl;
	@service router;
	@service('oncall-schedule') scheduleService;
	@service currentAccount;

	@tracked createScheduleModalActive = false;
	@tracked meta;
	@tracked currentPage = 1;
	@tracked perPage;
	@tracked changedPageCount = false;
	@tracked customPerPageCounts;
	@tracked schedules = this.args.model;
	@tracked newSchedule;
	@tracked searchTerm = '';
	@tracked isSearchEnabled = !!this.args.model.length;

    get breadcrumbs() {
        return [{
            title: this.intl.t("fs.oncall_schedule.title"),
            testId: 'oncall-schedule-title'
        }]
    }
	get emptyState() {
		if(this.searchTerm) {
			return {
				img: '/a/assets/images/empty-states/no-schedule-result.svg',
				msg: this.intl.t('fs.oncall_schedule.schedule.no_search_result', {term: this.searchTerm})
			}
		} else {
			return {
				img: '/a/assets/images/empty-states/no-schedule.svg',
				msg: htmlSafe(this.intl.t('fs.oncall_schedule.schedule.no_schedule_text'))
			}
		}
	}

	@(task(function* () {
		window.scrollTo(0,0);
		this.schedules = yield this.scheduleService.fetchScheduleList.perform(this.currentPage, this.perPage, this.searchTerm);
		this.setPageMeta();
	}).drop()) getScheduleList;

	constructor() {
		super(...arguments);
		this.setPageMeta();
	}

	setPageMeta() {
		this.meta = this.schedules.meta;
		if(!this.changedPageCount && this.schedules.length) {
			const itemsCount =  Math.ceil(this.meta.total_items / 10);
			const items = itemsCount * 10;
			this.perPage = items > MAX_PER_PAGE_COUNT ? MAX_PER_PAGE_COUNT : items;
			this.customPerPageCounts = PER_PAGE_COUNT_OPTIONS.slice(0,itemsCount);
		}
	}

	@action
	onSaveSuccess(schedule) {
		this.createScheduleModalActive = false;
		this.router.transitionTo('admin.itom.oncall-schedules.show.shift.new', schedule.id);
	}

	@action
	toggleCreateScheduleModalActive() {
		this.newSchedule = this.store.createRecord('schedule');
		this.createScheduleModalActive = true;
	}

	@action
	cancelModal() {
		this.createScheduleModalActive = false;
	}

	@action
	onPageSizeChange(pageSize) {
		this.changedPageCount = true;
		this.currentPage = 1;
		this.perPage = pageSize;
		this.getScheduleList.perform();
	}

	@action
	onPageChange(page) {
		this.currentPage = page;
		this.getScheduleList.perform();
	}

	@action
	onSearch() {
		this.changedPageCount = false;
		this.currentPage = 1;
		this.getScheduleList.perform();
	}

	@action
	onSearchInvalidLength() {
		if(!this.searchTerm) {
			this.changedPageCount = false;
			this.perPage = MAX_PER_PAGE_COUNT;
			this.currentPage = 1;
			this.getScheduleList.perform();
		}
	}

}

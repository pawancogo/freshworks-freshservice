import Component from '@glimmer/component';
import { tableHeadersBuilder } from 'freshservice/utils/ember-table-utils';
import { inject as service } from '@ember/service';
import { getMinDate, getMaxDate, helpdeskDateFormats } from 'freshservice/constants/date-time';
import EmberObject, { action } from '@ember/object';
import { tracked } from "@glimmer/tracking";
import moment from 'moment';
import {TABLE_CONFIG, HEADERS, ACTION_BADGE_MAP, DEFAULT_PAGE_SIZE, DEFAULT_DATE_SELECT_VALUE, FORM_SCHEMA } from 'freshservice/constants/day-pass';

export default class ActivitiesComponent extends Component {
	@service fetch;
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service flashMessages;
	@service store;

	@tracked activities = [];
	@tracked isDataLoading = true;
	@tracked currentPage = 1;
	@tracked totalLoadedPages = 1;
	@tracked count = 0;
	@tracked pageTokenMap = {};
	@tracked showExportButton = false;

	perPage = DEFAULT_PAGE_SIZE;
	defaultDate =  this.currentUser.moment.moment().startOf('day').locale('en').toISOString();
	dateFormat = helpdeskDateFormats[this.currentAccount.dateFormat];

	@tracked modelSchema = EmberObject.create({
		activitiesCustomDate: this.defaultDate,
		activitiesDateRangeSelect: DEFAULT_DATE_SELECT_VALUE
	});

	formSchema = FORM_SCHEMA(this.intl, this.dateFormat, getMinDate(2011), getMaxDate());

	columns = tableHeadersBuilder({
		headers: HEADERS(this.intl),
		tableConfig: TABLE_CONFIG,
		checkboxColumn: false,
		fixedColsDragHandleColumn: TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		service: {},
	});
	config = {};


	get currentStartToken() {
		return this.activities[this.perPage - 1]?.startToken;
	}
	constructor() {
		super(...arguments);
		this.loadActivities();
	}

	async loadActivities(token) {
		this.isDataLoading = true;
		try {
			const query = this.generateDateRange();
			if(token) {
				query['start_token'] = token;
			}
			const model = await this.store.query('day-pass-activity', query);
			const activities = model.toArray();
			this.activities = activities.map(activity => {
				activity.action = ACTION_BADGE_MAP[activity.action];
				return activity;
			})
			if(this.currentStartToken && !this.pageTokenMap[this.currentPage + 1]) {
				this.pageTokenMap[this.currentPage + 1] = this.currentStartToken;
				this.totalLoadedPages = this.currentPage + 1;
			}
			this.count = this.totalLoadedPages * this.perPage;
			if (this.activities.length > 0) {
				this.showExportButton = true;
			}
		}
		catch(e) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			console.log(e);
		} finally {
			this.isDataLoading = false;
		}
	}

	async exportAllActivities() {
		const url = 'admin/day-passes/export-activities';
		this.fetch.request(url, { method: 'GET' }).then(() => {
			this.flashMessages.info(this.intl.t('fs.day_pass_management.export_success_msg'));
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}

	generateDateRange(){
		const rangeType = this.modelSchema.activitiesDateRangeSelect;

		if (rangeType === DEFAULT_DATE_SELECT_VALUE) {
			return {};
		} 

		const customDate = this.modelSchema.activitiesCustomDate || this.defaultDate;
		const getStartOfDayUnix = (subtractDays) => moment().subtract(subtractDays, 'day').startOf('day').unix();
		const dateToUnixMap = {
			'today': moment().startOf('day').unix(),
			'yesterday': getStartOfDayUnix(1),
			'week': getStartOfDayUnix(6),
			'month': getStartOfDayUnix(29),
			'quarter': getStartOfDayUnix(89)
		}

		const fromTimestamp = dateToUnixMap[rangeType] || moment(customDate).startOf('day').unix();

		const toTimestamp = moment().unix();
		return {
			start_time: fromTimestamp,
			end_time: toTimestamp
		};
	}

	resetActivities() {
		this.currentPage = 1;
		this.totalLoadedPages = 1;
		this.pageTokenMap = {};
	}

	@action
	onPageChange(page) {
		this.currentPage = page;
		this.loadActivities(this.pageTokenMap[this.currentPage]);
	}

	@action
	update(model, property, value){
		model.set(property, value);
		this.resetActivities();
		this.loadActivities();
	}

	@action
	exportActivities() {
		this.exportAllActivities();
	}
}

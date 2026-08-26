import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { copy } from 'ember-copy';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { debounce } from '@ember/runloop';
import {
	TIME_OF_THE_DAY,
	DAYS_OF_THE_WEEK,
	views,
	RTL_LANGUAGES,
	getMonthOfYear,
} from 'freshservice/constants/admin/itom/oncall-schedules';
import moment from 'moment';
import { setDefaultOffset } from 'freshservice/utils/default-offset-date';
import hashCode from 'freshservice/utils/hash-code';

export default class AdminItomOnCallSchedulesTimelineComponent extends Component {
	@service moment;
	@service fetch;
	@service intl;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;

	@tracked timeLineView = {};
	@tracked currentView = 'week';
	@tracked timeLineColumns = 7;
	@tracked lastTimelineWidth =
		window.innerWidth - (this.args.shiftPage ? 271 : 305);
	@tracked layers = [
		{ name: 'Primary' },
		{ name: 'Secondary' },
		{ name: 'Tertiary' },
	];
	@tracked targetEle = '';
	@tracked currentEvent = {};
	@tracked previousEvent;
	popperOptions = {};
	views = views;
	resizeObserver = undefined;
	currentLocale = this.currentUser.language || this.currentAccount.language;
	timeFormat =
		this.currentUser.timeFormat || this.currentAccount.timeFormat || '12h'; // default: 12h
	asideWidth = 175; // width of the column header
	resizeThreshold = 50; // Minimum width change in pixels to trigger update
	lastViewportWidth = window.innerWidth; // Track actual viewport width
	@tracked deleteModalActive = false;
	@tracked currentOverrideModel;
	@tracked currentroster;

	constructor() {
		super(...arguments);
		this.renderTimeline();
		this.resizeObserver = new ResizeObserver(this.debouncedOnResize.bind(this));
	}

	get isRTL() {
		return RTL_LANGUAGES.includes(this.currentLocale);
	}

	renderTimeline() {
		this.currentMoment = moment();
		this.currentDate = {
			date: this.currentMoment.date(),
			month: this.currentMoment.month(),
			year: this.currentMoment.year(),
			day: this.currentMoment.day(),
			namedMonth: getMonthOfYear(this.intl, this.currentMoment.month()),
			namedWeek: this.intl.t(
				`fs.oncall_schedule.shift.short_days.${
					DAYS_OF_THE_WEEK[this.currentMoment.day()]
				}`
			),
		};
		this.timeLineView = this.startEndofTimeline(this.currentMoment);
	}

	debouncedOnResize(entries) {
		debounce(this, this.onResize, entries, 300);
	}

	onResize(entries) {
		let currentTimelineWidth;
		const currentViewportWidth = window.innerWidth;

		entries.forEach((entry) => {
			if (entry.contentBoxSize) {
				const contentBoxSize = Array.isArray(entry.contentBoxSize)
					? entry.contentBoxSize[0]
					: entry.contentBoxSize;
				currentTimelineWidth =
					Math.floor(contentBoxSize.inlineSize) - this.asideWidth;
			} else {
				// Firefox considers `contentBoxSize` as a single content rect, rather than an array
				currentTimelineWidth =
					Math.floor(entry.contentRect.width) - this.asideWidth;
			}
		});

		// Check if viewport actually changed (not just popup/sidebar)
		const viewportChanged =
			Math.abs(currentViewportWidth - this.lastViewportWidth) > 10;
		const timelineWidthDifference = Math.abs(
			currentTimelineWidth - this.lastTimelineWidth
		);

		// Only update if:
		// 1. currentTimelineWidth is valid (> 0)
		// 2. currentTimelineWidth difference exceeds threshold OR viewport actually changed
		if (currentTimelineWidth > 0) {
			this.lastTimelineWidth = currentTimelineWidth;
			this.lastViewportWidth = currentViewportWidth;
			if (timelineWidthDifference >= this.resizeThreshold || viewportChanged) {
				this.args.onUpdate(
					this.args.shiftId,
					this.timeLineView.startDate,
					this.timeLineView.endDate
				);
			}
		}
	}

	@action
	addResizeObserver(event) {
		this.resizeObserver.observe(event);
	}

	@action
	removeResizeObserver(event) {
		this.resizeObserver.unobserve(event);
	}

	@action
	setPosition(ele, args) {
		let startDate = args[2];
		let endDate = args[3];
		if (this.args.timezone) {
			startDate = moment.tz(
				args[2].format('YYYY-MM-DD[T]HH:mm:ss'),
				this.args.timezone
			);
			startDate = setDefaultOffset(startDate, this.args.timezone);
			endDate = moment.tz(
				args[3].format('YYYY-MM-DD[T]HH:mm:ss'),
				this.args.timezone
			);
			endDate = setDefaultOffset(endDate, this.args.timezone);
		}
		let left = (args[5] * moment(args[0]).diff(startDate)) / args[4];
		let right = (args[5] * moment(endDate).diff(moment(args[1]))) / args[4];
		let eventWidth = args[5] - left - right;
		left = left < 0 ? 0 : left;
		right = right < 0 ? 0 : right;

		if (eventWidth < 40) {
			ele.children[0].innerHTML = '';
		}
		let currentTime = moment();
		// Event standard offset
		let janOffset = moment({ M: 0, d: 1 }).tz(this.args.timezone).utcOffset();
		let julOffset = moment({ M: 6, d: 1 }).tz(this.args.timezone).utcOffset();
		const standard_offset = Math.min(janOffset, julOffset);
		// Offset for the current day in the event timezone
		const current_offset = moment().tz(this.args.timezone).utcOffset();
		// If event is in dst time period then add 1 hr offset to current time
		if (standard_offset !== current_offset) {
			currentTime = currentTime.add(60, 'minutes');
		}
		if (moment(args[1]).isBefore(currentTime)) {
			ele.classList.add('old-shift');
		}
		if (
			moment(args[0]).isAfter(endDate) ||
			moment(args[1]).isBefore(startDate)
		) {
			ele.style.display = 'none';
		}
		if (right + eventWidth / 2 < 150) {
			ele.classList.add('right-align');
		}
		if (this.isRTL) {
			ele.style.right = `${left}px`;
			ele.style.left = `${right}px`;
		} else {
			ele.style.left = `${left}px`;
			ele.style.right = `${right}px`;
		}
	}

	setColor(ele, args) {
		let name = args[0].user.name;
		let hash = hashCode(name);
		let index = Math.abs(hash % 25);
		ele.classList.add(`shift-col-${index}`);
		ele.classList.add(`border-col-${index}`);
		if (args[0].overridden) {
			ele.classList.add('override');
		}
	}

	month(number) {
		return getMonthOfYear(this.intl, number);
	}

	day(number) {
		return DAYS_OF_THE_WEEK[number];
	}

	startEndofTimeline(timelineDate) {
		let view = {};
		switch (this.currentView) {
			case 'day':
				view.startDate = timelineDate.clone().startOf('day');
				view.endDate = timelineDate.clone().endOf('day');
				this.timeLineColumns = 6;
				view.columns = this.getTime();
				break;
			case 'week':
				view.startDate = timelineDate.clone().startOf('week');
				view.endDate = timelineDate.clone().endOf('week');
				this.timeLineColumns = 7;
				view.columns = this.getDays(
					view.startDate,
					view.endDate,
					view.startDate.clone().endOf('month').date()
				);
				break;
		}
		view.duration = view.endDate.diff(view.startDate);
		view.formattedStartDate = view.startDate.format('DD MMMM, YYYY');
		view.formattedEndDate = view.endDate.format('DD MMMM, YYYY');
		return view;
	}

	getTime() {
		let timeOfTheDay = [];
		let localTimeFormat =
			this.timeFormat == '12h' ? 'label12format' : 'label24format';
		TIME_OF_THE_DAY.forEach(function (time) {
			time.label = time[localTimeFormat];
			timeOfTheDay.push(time);
		});
		return timeOfTheDay;
	}

	getDays(startDate, endDate, lastDayOfMonth) {
		let days = [];
		let day = {
			date: startDate.date(),
			month: startDate.month(),
			year: startDate.year(),
			day: startDate.day(),
			namedMonth: getMonthOfYear(this.intl, startDate.month()),
			namedWeek: this.intl.t(
				`fs.oncall_schedule.shift.short_days.${
					DAYS_OF_THE_WEEK[startDate.day()]
				}`
			),
		};
		let isReachedEnd = true;
		while (isReachedEnd) {
			days.push(copy(day, true));
			day.date++;
			day.day++;
			if (day.date > lastDayOfMonth) {
				day.date = 1;
				day.month++;
			}
			if (day.month > 11) {
				day.month = 0;
				day.year++;
			}
			if (day.day > 6) {
				day.day = 0;
			}
			day.namedMonth = getMonthOfYear(this.intl, day.month);
			day.namedWeek = this.intl.t(
				`fs.oncall_schedule.shift.short_days.${DAYS_OF_THE_WEEK[day.day]}`
			);
			if (moment(new Date(day.year, day.month, day.date)).isAfter(endDate)) {
				isReachedEnd = false;
			}
		}
		return days;
	}

	@action
	updateView(selectedView) {
		this.currentView = selectedView;
		if (
			selectedView == 'day' &&
			moment().clone().startOf('week').isSame(this.timeLineView.startDate)
		) {
			set(this.timeLineView, 'startDate', moment());
		}
		this.timeLineView = this.startEndofTimeline(this.timeLineView.startDate);
		this.args.onUpdate(
			this.args.shiftId,
			this.timeLineView.startDate,
			this.timeLineView.endDate
		);
	}

	@action
	nextPage() {
		this.timelineDate = this.timeLineView.endDate.clone().add(1, 'days');
		this.timeLineView = this.startEndofTimeline(this.timelineDate);
		this.args.onUpdate(
			this.args.shiftId,
			this.timeLineView.startDate,
			this.timeLineView.endDate
		);
	}

	@action
	previousPage() {
		switch (this.currentView) {
			case 'day':
				this.timelineDate = this.timeLineView.startDate
					.clone()
					.subtract(1, 'days');
				break;
			case 'week':
				this.timelineDate = this.timeLineView.startDate
					.clone()
					.subtract(1, 'weeks');
				break;
		}
		this.timeLineView = this.startEndofTimeline(this.timelineDate);
		this.args.onUpdate(
			this.args.shiftId,
			this.timeLineView.startDate,
			this.timeLineView.endDate
		);
	}

	@action
	showInfo(event, e) {
		e.stopPropagation();
		if (this.args.onOverride) {
			this.previousEvent = this.currentEvent;
			this.currentEvent = event;
			if (this.previousEvent) {
				set(this.previousEvent, 'showTooltip', false);
			}
			set(this.currentEvent, 'targetEle', e.target.id);
			set(this.currentEvent, 'showTooltip', true);
		}
	}
	@action
	hideInfo() {
		set(this.currentEvent, 'showTooltip', false);
	}

	@action
	deleteEventDialog(shiftOverrideModel, roster) {
		this.currentOverrideModel = shiftOverrideModel;
		this.currentroster = roster;
		this.deleteModalActive = true;
	}

	@action
	deleteAlert() {
		this.currentOverrideModel.action = 'DESTROY';
		this.args.onOverride(this.currentOverrideModel, this.currentroster);
		this.deleteModalActive = false;
	}

	@action
	getMeforUser(user) {
		if (user && user.product_user_id == this.currentUser.userId)
			return `(${this.intl.t('fs.common.me')})`;
	}
}

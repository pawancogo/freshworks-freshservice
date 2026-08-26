import Component from '@glimmer/component';

import { run } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { timeZoneMap } from 'freshservice/constants/date-time';
import { deepMergeObject, openUrl } from 'freshservice/utils/common';
import { createNamedTimeZonePlugin } from 'freshservice/utils/full-calendar';

export default class ModuleCalendarCoreCalendarComponent extends Component {
	calendar = null;

	@service intl;
	@service moment;
	@service flashMessages;
	@service currentUser;

	@tracked filterState = true;
	@tracked exportModalState = false;
	@tracked currentView = 'timeGridWeek';

	get mountAt() {
		return this.args.mountAt || 'fullcalendar_container'
	}

	get isImportingLib() {
		return this.dynamicImportFullcalendar.isRunning;
	}

	/**
	 * Override calendar options in the child component
	 */
	get extendedCalendarOptions() {
		return {};
	}

	constructor() {
		super(...arguments);
		this.dynamicImportFullcalendar.perform();
	}

	willDestroy() {
		this.calendar && this.calendar.destroy();
	}

	getDayAndWeekHeaderFormat(args) {
		return {
			html: `<span class="fc-col-header-cell-weekday">${this.moment.moment(args.date).format(args.weekdayFormat).toUpperCase()}</span> <span class="fc-col-header-cell-day">${this.moment.moment(args.date).format(args.dayFormat)}</span>`
		}
	}

	/**
	 * Before calendar render add any addtional configuraiton in child component
	 */
	beforeCalendarRender() { }

	@task(function* () {
		try {
			let core = yield import('@fullcalendar/core');
			this.calendarLib = core.Calendar;
			let dayGridPlugin = yield import('@fullcalendar/daygrid');
			let timeGridPlugin = yield import('@fullcalendar/timegrid');
			let commonModule = yield import('@fullcalendar/common');
			this.plugins = [createNamedTimeZonePlugin(commonModule), dayGridPlugin.default, timeGridPlugin.default];
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			run.later(() => openUrl('dashboard'), 1000);
		}

	}).restartable() dynamicImportFullcalendar;

	@action
	didInsertSchedulerElement(currentEntity, ele) {
		let options = {
			plugins: this.plugins, // plugins
			aspectRatio: 1.65, // sets the heights of calendar
			timeZone: timeZoneMap[this.currentUser.timeZone], // user timezone
			initialView: this.currentView, // initial views
			nowIndicator: true, // current time indicator
			fixedWeekCount: false, // depend on the month show the week in month view
			dayMaxEventRows: 4, // max event in month and all view, this includes the +more link if present,
			moreLinkContent: ({ num }) => {
				return `+${num} ${this.intl.t('fs.common.more')}`;
			},
			navLinks: true,
			headerToolbar: {
				left: 'title',
				center: '',
				right: currentEntity === 'change' ? 'export,prev,next timeGridDay,timeGridWeek,dayGridMonth,filter' : 'prev,next timeGridDay,timeGridWeek,dayGridMonth'
			},
			customButtons: {
				export: {
					click: () => {
						this.exportModalState = true;
					}
				},
				filter: {
					click: () => {
						this.filterState = !this.filterState;
						this.calendar.render();
						this.calendar.updateSize();
					}
				}
			},
			buttonText: {
				day: this.intl.t('fs.common.date.day'),
				week: this.intl.t('fs.common.date.week'),
				month: this.intl.t('fs.common.month')
			},
			allDayContent: () => {
				return this.intl.t('fs.common.all_day');
			},
			allDaySlot: true, // show all day slot
			slotDuration: { hour: 1 }, // time grid show slot as 1 hour,
			slotLabelFormat: [ // The time will rendered as 2:00 AM with the below cofiguration
				{
					hour: 'numeric',
					minute: '2-digit',
					omitZeroMinute: false,
					meridiem: 'long'
				}
			],
			defaultTimedEventDuration: '00:30', //default time duration when end date is null
			views: {
				timeGridWeek: {
					titleFormat: {
						day: 'numeric',
						month: 'short',
						year: 'numeric',
						omitCommas: true
					},
					dayHeaderContent: (args) => {
						return this.getDayAndWeekHeaderFormat({ date: args.date, dayFormat: 'DD', weekdayFormat: 'ddd' })
					}
				},
				timeGridDay: {
					titleFormat: {
						month: 'long',
						year: 'numeric'
					},
					dayHeaderContent: (args) => {
						return this.getDayAndWeekHeaderFormat({
							date: args.date,
							dayFormat: 'D',
							weekdayFormat: 'ddd'
						});
					}
				}
			},
			viewDidMount: ({ view }) => {
				view.calendar.refetchEvents();
			}
		};

		deepMergeObject(options, this.extendedCalendarOptions)
		set(this, 'calendar', new this.calendarLib(ele, options))
		this.beforeCalendarRender();
		this.calendar.render();
	}

	@action
	setCurrentView(view) {
		this.currentView = view;
	}
}

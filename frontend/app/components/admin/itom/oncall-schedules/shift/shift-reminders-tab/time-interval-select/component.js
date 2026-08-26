import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import TimeUtil from 'freshservice/utils/time-util';
import { SHIFT_REMINDER_INTERVAL_IN_MINS, MAX_SHIFT_REMINDER_IN_HOURS, MIN_SHIFT_REMINDER_IN_MINS } from 'freshservice/constants/admin/itom/shift'; 

export default class TimeIntervalSelectComponent extends Component {
	@tracked timeOptions = [];

	constructor() {
		super(...arguments);
		this.generateTimeOptions();
	}

	/**
	 * Generates time interval options for shift reminders.
	 * Creates an array of time options from 0 to maxHours in specified intervals.
	 * Each option contains a value in minutes and a formatted time label.
	 * 
	 * @returns {void} Sets this.timeOptions array with {value: number, label: string} objects
	 */
	generateTimeOptions() {
		const maxHours = this.args.maxHours || MAX_SHIFT_REMINDER_IN_HOURS;
		const minMinutes = this.args.minMinutes || MIN_SHIFT_REMINDER_IN_MINS;
		const intervalMinutes = this.args.intervalMinutes || SHIFT_REMINDER_INTERVAL_IN_MINS;

		const options = [];
		let currentMinutes = minMinutes;
		const maxTotalMinutes = maxHours * 60;

		while (currentMinutes <= maxTotalMinutes) {
			const formattedTime = TimeUtil.getTimeStringFromSeconds(currentMinutes * 60);
			
			options.push({
				value: currentMinutes,
				label: formattedTime,
			});

			currentMinutes += intervalMinutes;
		}

		this.timeOptions = options;
	}
}

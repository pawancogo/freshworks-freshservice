import TimeUtil from "freshservice/utils/time-util";

const setLocaleAndTimeZoneForMoment = (hooks, locale = "en", timeZone = "Chennai") => {

	hooks.beforeEach(async function () {
		let currentUser = this.owner.lookup("service:current-user") || {};
		let userTimezone = TimeUtil.getMappedTimeZone(
			currentUser.timeZone || timeZone
		);
		let userLanguage = TimeUtil.getMappedTimeLocales(
			currentUser.language || locale
		);

		this.moment = this.owner.lookup("service:moment");
		this.moment.setTimeZone(userTimezone);
		this.moment.setLocale(userLanguage);
	});

	hooks.afterEach(function () {});
};

export { setLocaleAndTimeZoneForMoment };

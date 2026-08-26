import { module, test } from 'qunit';
import { timeZoneMap, timeZone } from 'freshservice/constants/date-time';

module('Unit | constants | date-time', function () {
	test('timeZoneMap: Astana remaps to Asia/Almaty', function (assert) {
		assert.strictEqual(
			timeZoneMap.Astana,
			'Asia/Almaty',
			'Astana should resolve to IANA zone Asia/Almaty (Astana renamed to Almaty in tz data)'
		);
		assert.strictEqual(
			timeZoneMap.Almaty,
			'Asia/Almaty',
			'canonical Almaty label should use the same IANA zone'
		);
	});

	test('timeZone: GMT+05:00 group includes both Astana and Almaty', function (assert) {
		const gmt5Values = timeZone
			.filter((tz) => tz.name.startsWith('(GMT+05:00)'))
			.map((tz) => tz.value);

		assert.true(
			gmt5Values.includes('Astana'),
			'original key Astana must remain in the GMT+05:00 bucket for dropdowns'
		);
		assert.true(
			gmt5Values.includes('Almaty'),
			'canonical Almaty must remain in the GMT+05:00 bucket for dropdowns'
		);
	});
});

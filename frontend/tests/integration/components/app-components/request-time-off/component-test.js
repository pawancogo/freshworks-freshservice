import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import requestTimeOff from 'freshservice/tests/pages/components/app-components/request-time-off/request-time-off';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import { pad } from 'freshservice/utils/common';
import { selectChoose } from 'ember-power-select/test-support';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import moment from 'moment';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

const TEST_USER = {
	privileges: ['request_for_absence_for_someone_else'],
};

let TIME_OFF_ENTRIES = {
	time_off_requests: [
		{
			id: 123,
			start_date: moment(new Date()).add(1, 'days').format('YYYY-MM-DD'),
			end_date: moment(new Date()).add(2, 'days').format('YYYY-MM-DD'),
		},
		{
			id: 124,
			start_date: moment(new Date()).format('YYYY-MM-DD'),
			end_date: moment(new Date()).add(1, 'days').format('YYYY-MM-DD'),
		},
		{
			id: 125,
			start_date: moment().subtract(2, 'days').format('YYYY-MM-DD'),
			end_date: moment().subtract(1, 'days').format('YYYY-MM-DD'),
		},
	],
};

async function dateFieldDataFill(field, value) {
	let [year, mon] = value.split('-');
	let updatedMonValue = pad(`${mon - 1}`, 2);
	await FormFields.calendarSelectAnySingleDate(
		field,
		updatedMonValue,
		year,
		value
	);
}

module(
	'Integration | Component | App Components | Request Time Off',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);
		setLocaleAndTimeZoneForMoment(hooks);

		hooks.beforeEach(function () {
			this.moment = this.owner.lookup('service:moment');
			this.setProperties({
				toggleModal: true,
			});
			this.server.get('/api/_/time-off/requests/', TIME_OFF_ENTRIES, 200);
			stubCurrentUser(TEST_USER);
		});

		test('Should show the list of time off entries', async function (assert) {
			await render(hbs`
						<AppComponents::RequestTimeOff @toggleModal={{this.toggleModal}} />
    			`);
			assert.equal(
				requestTimeOff.timeOffEntries.length,
				TIME_OFF_ENTRIES.time_off_requests.length
			);
		});

		test('Should delete the entry of upcoming time off', async function (assert) {
			const successFlash = spyFlashMessage('success');
			this.server.delete('/api/_/time-off/requests/:id', {}, 204);
			await render(hbs`
						<AppComponents::RequestTimeOff @toggleModal={{this.toggleModal}} />
    			`);
			await requestTimeOff.timeOffEntries[0].hoverContent();
			await requestTimeOff.clickActionBtn();
			await requestTimeOff.clickDltBtn();
			await requestTimeOff.clickDltConfirmBtn();
			assert.true(
				successFlash.calledWith(
					this.intl.t('fs.request_time_off.dlt_success_msg')
				),
				'Time off entry delete success message'
			);
		});

		test('Request for agents dropdown excludes deleted agents', async function (assert) {
			await render(hbs`
						<AppComponents::RequestTimeOff @toggleModal={{this.toggleModal}} />
    			`);
			await requestTimeOff.clickAddRtoBtn();
			await requestTimeOff.checkReqFor();
			await requestTimeOff.reqSelectorTrigger();
			const optionTexts = requestTimeOff.reqSelectorOptions.map((el) => el.text);

			assert.notOk(optionTexts.includes('Rachel'), 'deleted agents are not listed');
			assert.ok(optionTexts.includes('Jack'), 'active agents are listed');
		});

		test('Should add a new entry from the from', async function (assert) {
			const successFlash = spyFlashMessage('success');
			this.server.post('/api/_/time-off/requests/', {}, 201);
			await render(hbs`
						<AppComponents::RequestTimeOff @toggleModal={{this.toggleModal}} />
    			`);
			await requestTimeOff.clickAddRtoBtn();
			await dateFieldDataFill('from', '2030-06-03');
			await dateFieldDataFill('to', '2030-06-05');
			await requestTimeOff.checkReqFor();
			await selectChoose(requestTimeOff.reqSelector, 'Jack');
			await requestTimeOff.clickSave();

			assert.true(
				successFlash.calledWith(
					this.intl.t('fs.request_time_off.add_success_msg')
				),
				'Time off entry add success message'
			);
		});

		test('Should update the time entry', async function (assert) {
			const successFlash = spyFlashMessage('success');
			this.server.put('/api/_/time-off/requests/:id', {}, 200);
			await render(hbs`
						<AppComponents::RequestTimeOff @toggleModal={{this.toggleModal}} />
    			`);
			await requestTimeOff.timeOffEntries[0].hoverContent();
			await requestTimeOff.clickActionBtn();
			await requestTimeOff.clickEdit();
			await dateFieldDataFill(
				'from',
				moment(new Date()).add(1, 'days').format('YYYY-MM-DD')
			);
			await dateFieldDataFill(
				'to',
				moment(new Date()).add(2, 'days').format('YYYY-MM-DD')
			);
			await requestTimeOff.clickSave();

			assert.true(
				successFlash.calledWith(
					this.intl.t('fs.request_time_off.edit_success_msg')
				),
				'Time off entry update success message'
			);
		});

		test('Should show the error msg while loading the time off entries', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.server.get('/api/_/time-off/requests/', {}, 500);
			await render(hbs`
						<AppComponents::RequestTimeOff @toggleModal={{this.toggleModal}} />
    			`);
			assert.true(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')),
				'Time off entry load error message'
			);
		});

		test('Should show the error msg when POST api fails while creating the time entry', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.server.post('/api/_/time-off/requests/', {}, 500);
			await render(hbs`
						<AppComponents::RequestTimeOff @toggleModal={{this.toggleModal}} />
    			`);
			await requestTimeOff.clickAddRtoBtn();
			await requestTimeOff.clickCancelBtn();

			await requestTimeOff.clickAddRtoBtn();
			await dateFieldDataFill(
				'from',
				moment(new Date()).add(1, 'days').format('YYYY-MM-DD')
			);
			await dateFieldDataFill(
				'to',
				moment(new Date()).add(2, 'days').format('YYYY-MM-DD')
			);
			await requestTimeOff.checkReqFor();
			await selectChoose(requestTimeOff.reqSelector, 'Jack');
			await requestTimeOff.clickSave();

			assert.true(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')),
				'Time off entry add error message'
			);
		});

		test('Should show the error msg when delete API fails', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			this.server.delete('/api/_/time-off/requests/:id', {}, 500);
			await render(hbs`
						<AppComponents::RequestTimeOff @toggleModal={{this.toggleModal}} />
    			`);
			await requestTimeOff.timeOffEntries[0].hoverContent();
			await requestTimeOff.clickActionBtn();
			await requestTimeOff.clickDltBtn();
			await requestTimeOff.clickDltConfirmBtn();
			assert.true(
				dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')),
				'Time off entry delete error message'
			);
		});
	}
);

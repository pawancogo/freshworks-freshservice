import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import Requester from 'freshservice/tests/pages/components/app-components/requester-info/requester';
import RequesterProfileSlider from 'freshservice/tests/pages/components/app-components/requester-info/requester-profile-slider';

module(
	'Integration | Component | app-components/requester-info/view-more-details',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		const TICKET_ID = 101;
		const REQUESTER_ID = 1001;

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.server.loadFixtures('tickets');
			this.server.loadFixtures('users');

			const ticket = await this.server.create('ticket', { id: TICKET_ID });
			const requester = await this.server.create('requester', {
				id: REQUESTER_ID,
				reporting_manager_id: 1,
			});
			this.store.pushPayload({
				ticket: { ...ticket.toJSON(), requester: requester.toJSON() },
			});
			const ticketModel = this.store.peekRecord('ticket', TICKET_ID);

			this.set('ticketModel', ticketModel);
			this.set('user', ticketModel.requester);
		});

		hooks.afterEach(function () {
			// Reset mutated globals/services
			delete window.triggerMkpCtiDialer;
		});

		test('should open and close requester profile slider on click', async function (assert) {
			assert.expect(3);
			await render(hbs`
				<AppComponents::RequesterInfo::ViewMoreDetails
					@ticketModel={{this.ticketModel}}
					@user={{this.user}}
				/>
			`);

			assert.notOk(
				RequesterProfileSlider.isVisible,
				'Requester profile slider is hidden initially'
			);

			await Requester.clickViewMoreBtn();

			assert.ok(
				RequesterProfileSlider.isVisible,
				'Requester profile slider is visible after clicking'
			);

			await RequesterProfileSlider.close();

			assert.notOk(
				RequesterProfileSlider.isVisible,
				'Requester profile slider closes'
			);
		});

		test('native cti', async function (assert) {
			assert.expect(2);
			const nativeIntegrationService = this.owner.lookup(
				'service:native-integration'
			);
			nativeIntegrationService.installedApps = ['cti'];
			this.server.get('/api/_/application/cti/widget', () => {
				return {
					widget_data: { app_info: { configs: { click_to_dial: '1' } } },
				};
			});

			await render(hbs`
				<AppComponents::RequesterInfo::ViewMoreDetails
					@ticketModel={{this.ticketModel}}
					@user={{this.user}}
				/>
			`);

			await Requester.clickViewMoreBtn();

			assert.ok(
				RequesterProfileSlider.isVisible,
				'Requester profile slider is visible after clicking'
			);

			await click('#work_phone');

			assert.ok(
				RequesterProfileSlider.isVisible,
				'Requester profile slider is visible after clicking'
			);
		});

		test('mkp cti', async function (assert) {
			assert.expect(2);
			const mkpSpy = sinon.spy();
			window.triggerMkpCtiDialer = mkpSpy;

			await render(hbs`
				<AppComponents::RequesterInfo::ViewMoreDetails
					@ticketModel={{this.ticketModel}}
					@user={{this.user}}
				/>
			`);

			await Requester.clickViewMoreBtn();

			assert.ok(
				RequesterProfileSlider.isVisible,
				'Requester profile slider is visible after clicking'
			);

			await click('#work_phone');

			assert.ok(mkpSpy.calledOnce, 'MKP dialer invoked');
		});
	}
);

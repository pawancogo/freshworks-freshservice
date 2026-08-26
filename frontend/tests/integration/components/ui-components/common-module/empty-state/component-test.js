import { module, test } from 'qunit';
import sinon from 'sinon';

import { setupRenderingTest,  } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from "ember-cli-mirage/test-support";
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import EmptyState from 'freshservice/tests/pages/components/ui-components/common-module/empty-states';

const ConfigWithButtonCTA = {
	module: 'change',
	module_key: 'change',
	title: 'fs.changes.empty_state.title',
	desc: 'fs.changes.empty_state.desc',
	img: '/a/assets/images/module-changes/empty-state.svg',
	cta: {
		type: 'button',
		url: '/a/changes/new',
		text: 'fs.changes.empty_state.cta',
	},
};

const ConfigWithCardCTA = {
	module: 'tickets',
	title: 'fs.tickets.empty_state.title',
	desc: 'fs.tickets.empty_state.desc',
	img: '/a/assets/images/module-tickets/empty-state.svg',
	cta: {
		type: 'cards',
		cards: [
			{
				title: 'fs.tickets.empty_state.cta.helpdesk_email.title',
				desc: 'fs.tickets.empty_state.cta.helpdesk_email.desc',
				url: '/admin/email_configs/new',
				icon: 'mail-box',
			},
			{
				title: 'fs.tickets.empty_state.cta.support_portal.title',
				desc: 'fs.tickets.empty_state.cta.support_portal.desc',
				url: '/catalog/items',
				icon: 'service-portal',
			},
			{
				title: 'fs.tickets.empty_state.cta.ticket_form.title',
				desc: 'fs.tickets.empty_state.cta.ticket_form.desc',
				action: 'testAction',
				icon: 'create',
			},
		],
	},
};

module('Integration | Component | ui-components/common-module/empty-state', function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupMirage(hooks);
		setupSinonSandbox(hooks);

		const renderComponent = () => {
			return render(hbs`<UiComponents::CommonModule::EmptyState
			@data={{this.emptyStateConfig}}
			@testAction={{this.testAction}}
			@onSampleDataLoaded={{this.onSampleDataLoaded}}
			/>`);
		};

		hooks.beforeEach(async function (assert) {
			this.emptyStateService = this.owner.lookup('service:empty-state');
			this.set(
				'onSampleDataLoaded',
				sinon.fake(() => {
					assert.ok(true, 'onSampleDataLoaded is called when load-sample-data call succeeds');
				})
			);
			this.set(
				'testAction',
				sinon.fake(() => {
					assert.ok(true, 'testAction method is called');
				})
			);
		});

		test('it renders with button CTA', async function (assert) {
			this.set('emptyStateConfig', ConfigWithButtonCTA);
			await renderComponent();
			assert.ok(EmptyState.emptyStateVisible);
			assert.ok(EmptyState.emptyStateIllustrationVisible);
			assert.equal(EmptyState.emptyStateHeaderText, this.intl.t(ConfigWithButtonCTA.title));
			assert.equal(EmptyState.emptyStateDescText, this.intl.t(ConfigWithButtonCTA.desc));
			assert.equal(EmptyState.cta.buttonCTALink, ConfigWithButtonCTA.cta.url)

			await EmptyState.clickLoadSampleData();
		});

		test('it renders with card CTA', async function (assert) {
			this.set('emptyStateConfig', ConfigWithCardCTA);
			await renderComponent();
			assert.ok(EmptyState.emptyStateVisible, 'Empty state component is visible');

			assert.ok(EmptyState.cta.cardCTA[0].cardIconVisible, 'icon is visible');
			assert.equal(EmptyState.cta.cardCTA[0].cardTitleText, this.intl.t(ConfigWithCardCTA.cta.cards[0].title), 'title is as expected');
			assert.equal(EmptyState.cta.cardCTA[0].cardDescText, this.intl.t(ConfigWithCardCTA.cta.cards[0].desc), 'desc is as expected');
			assert.equal(EmptyState.cta.cardCTA[0].item.href, ConfigWithCardCTA.cta.cards[0].url, 'url is as expected');

			// Button card CTA
			EmptyState.cta.cardCTA[2].item.click();
		});

		test('It shows failure toaster when api fails', async function (assert) {
			this.set('emptyStateConfig', ConfigWithButtonCTA);
			let failureToastrSpy = spyFlashMessage("danger");
			const EXPECTED_TOASTR_MSG = this.intl.t("fs.empty_state.error_msg");
			const mockResponse = {
				failed_modules: ['change'],
				success_modules: []
			}


			this.server.post('/api/_/load-sample-data', () => mockResponse);
			await renderComponent();

			await EmptyState.clickLoadSampleData();
			assert.ok(
				failureToastrSpy.calledWith(EXPECTED_TOASTR_MSG),
				"Expected failure toastr is shown"
			)
		});

		test('It calls onSampleDataLoaded when api succeeds', async function () {
			this.set('emptyStateConfig', ConfigWithButtonCTA);
			const mockResponse = {
				failed_modules: [],
				success_modules: ['change']
			}
			this.server.post('/api/_/load-sample-data',() => mockResponse);
			await renderComponent();

			await EmptyState.clickLoadSampleData();
		});
	}
);

import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click } from '@ember/test-helpers';
import { create } from 'ember-cli-page-object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import SidebarPage from 'freshservice/tests/pages/components/module-tickets/details/sidebar';

const ACCOUNT_WITH_CHECKLIST_FF = {
	temp_features: ['esm_agent_checklist'],
};

const selectorFor = (widgetId) => `[data-test-id="widget-sidebar-icon-${widgetId}"]`;

/** Sidebar shows checklist only when @model.isServiceRequest and esm_agent_checklist; hide on incidents. */
const sidebarSnippet = hbs`
	<ModuleTickets::Details::Sidebar
		@model={{this.sidebarModel}}
		@isInvalidEntity={{this.isInvalidEntity}}
		@canViewTimeEntries={{this.canViewTimeEntries}}
		@canShowResponderWidget={{this.canShowResponderWidget}}
		@canShowCollabWidget={{this.canShowCollabWidget}}
		@canShowPostIncidentReportWidget={{this.canShowPostIncidentReportWidget}}
		@sidebarLoading={{this.sidebarLoading}}
	/>
`;


const page = create(SidebarPage);

module('Integration | Component | module-tickets/details/sidebar', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		this.sinon = getSinonContext();
		stubCurrentAccount(ACCOUNT_WITH_CHECKLIST_FF);
		this.set('sidebarModel', { isIncident: false, isServiceRequest: true });
		this.set('isInvalidEntity', false);
		this.set('canViewTimeEntries', true);
		this.set('canShowResponderWidget', true);
		this.set('canShowCollabWidget', true);
		this.set('canShowPostIncidentReportWidget', true);
		this.set('sidebarLoading', false);
	});


	test('shows Experience Score Card icon when canShowExperienceScoreCardWidget is true', async function (assert) {
		stubCurrentAccount({ temp_features: ['itsm_ticket_xla_policy'], msp: false });

		await render(hbs`
			<ModuleTickets::Details::Sidebar
				@model={{this.sidebarModel}}
				@canShowExperienceScoreCardWidget={{true}}
				@canShowResponderWidget={{true}}
				@canViewTimeEntries={{true}}
				@canShowCollabWidget={{true}}
				@canShowPostIncidentReportWidget={{false}}
				@isInvalidEntity={{false}}
			>
				<div id="experience-score-card-widget"></div>
			</ModuleTickets::Details::Sidebar>
		`);

		assert.ok(page.experienceScoreCardIcon.isVisible, 'Experience Score Card icon is present in sidebar');
	});

	test('hides Experience Score Card icon when canShowExperienceScoreCardWidget is false', async function (assert) {
		await render(hbs`
			<ModuleTickets::Details::Sidebar
				@model={{this.sidebarModel}}
				@canShowExperienceScoreCardWidget={{false}}
				@canShowResponderWidget={{true}}
				@canViewTimeEntries={{true}}
				@canShowCollabWidget={{true}}
				@canShowPostIncidentReportWidget={{false}}
				@isInvalidEntity={{false}}
			>
				<div id="experience-score-card-widget"></div>
			</ModuleTickets::Details::Sidebar>
		`);

		assert.notOk(page.experienceScoreCardIcon.isVisible, 'Experience Score Card icon is not in sidebar');
	});

	test('[test-id: 61808359, 61808362] defaultWidgetIcons includes all default widgets when permissions and checklist feature allow', async function (assert) {
		await render(sidebarSnippet);

		assert.dom(selectorFor('ticket-summary-widget')).exists('summary widget icon is present');
		assert.dom(selectorFor('req-info-widget')).exists('requester info widget icon is present');
		assert.dom(selectorFor('oncall-details-widget')).exists('responders widget icon is present');
		assert.dom(selectorFor('post-incident-report')).exists('post incident report widget icon is present');
		assert.dom(selectorFor('collaboration-widget')).exists('collaboration widget icon is present');
		assert.dom(selectorFor('properties-widget')).exists('properties widget icon is present');
		assert.dom(selectorFor('ticket-checklist-widget')).exists('checklist widget icon is present');
		assert.dom(selectorFor('time-entries-widget')).exists('time entries widget icon is present');
	});

	test('[test-id: 61808368, 61808381] clicking checklist sidebar icon scrolls to checklist widget panel', async function (assert) {
		await render(sidebarSnippet);

		const widgetsSidebar = this.owner.lookup('service:widgets-sidebar');
		const scrollStub = this.sinon.stub(widgetsSidebar, 'scrollToWidget');

		await click(selectorFor('ticket-checklist-widget'));

		assert.ok(
			scrollStub.calledOnceWithExactly('ticket-checklist-widget', true),
			'checklist quick-action uses accordion scroll so the panel can open before scroll'
		);
	});

	test('defaultWidgetIcons keeps only requester info and responders when entity is invalid', async function (assert) {
		this.set('isInvalidEntity', true);
		await render(sidebarSnippet);

		assert.dom(selectorFor('req-info-widget')).exists();
		assert.dom(selectorFor('oncall-details-widget')).exists('responders remains for invalid entity');

		assert.dom(selectorFor('ticket-summary-widget')).doesNotExist('summary hidden for invalid entity');
		assert.dom(selectorFor('time-entries-widget')).doesNotExist();
		assert.dom(selectorFor('ticket-checklist-widget')).doesNotExist();
		assert.dom(selectorFor('collaboration-widget')).doesNotExist();
		assert.dom(selectorFor('post-incident-report')).doesNotExist();
		assert.dom(selectorFor('properties-widget')).doesNotExist();
	});

	test('defaultWidgetIcons hides responders when canShowResponderWidget is false', async function (assert) {
		this.set('canShowResponderWidget', false);
		await render(sidebarSnippet);

		assert.dom(selectorFor('oncall-details-widget')).doesNotExist('responders widget hidden');
		assert.dom(selectorFor('req-info-widget')).exists('requester info still shown');
	});

	test('defaultWidgetIcons hides time entries when canViewTimeEntries is false', async function (assert) {
		this.set('canViewTimeEntries', false);
		await render(sidebarSnippet);

		assert.dom(selectorFor('time-entries-widget')).doesNotExist('time entries hidden without permission');
		assert.dom(selectorFor('ticket-summary-widget')).exists('other default widgets still shown');
	});

	test('defaultWidgetIcons hides collaboration when canShowCollabWidget is false', async function (assert) {
		this.set('canShowCollabWidget', false);
		await render(sidebarSnippet);

		assert.dom(selectorFor('collaboration-widget')).doesNotExist('collaboration hidden');
	});

	test('defaultWidgetIcons hides post incident report when canShowPostIncidentReportWidget is false', async function (assert) {
		this.set('canShowPostIncidentReportWidget', false);
		await render(sidebarSnippet);

		assert.dom(selectorFor('post-incident-report')).doesNotExist('post incident report hidden');
	});

	test('defaultWidgetIcons hides checklist when esm_agent_checklist temp feature is off', async function (assert) {
		stubCurrentAccount({ temp_features: [] });
		await render(sidebarSnippet);

		assert.dom(selectorFor('ticket-checklist-widget')).doesNotExist('checklist hidden without feature flag');
		assert.dom(selectorFor('ticket-summary-widget')).exists('other widgets still shown');
	});

	test('[test-id: 61814541] defaultWidgetIcons hides checklist on incident tickets even when esm_agent_checklist is enabled', async function (assert) {
		this.set('sidebarModel', { isIncident: true, isServiceRequest: false });
		await render(sidebarSnippet);

		assert.dom(selectorFor('ticket-checklist-widget')).doesNotExist('checklist not shown for incidents');
		assert.dom(selectorFor('ticket-summary-widget')).exists('summary still available on incident');
		assert.dom(selectorFor('req-info-widget')).exists('requester info still shown');
	});
});

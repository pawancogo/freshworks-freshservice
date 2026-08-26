import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled } from '@ember/test-helpers';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import Page from 'freshservice/tests/pages/components/app-components/time-entries/time-entries';
import { quickbooksPage } from 'freshservice/tests/pages/components/app-components/module-native-integrations/quickbooks';
import { harvestPage } from 'freshservice/tests/pages/components/app-components/module-native-integrations/harvest';
import { freshbookPage } from 'freshservice/tests/pages/components/app-components/module-native-integrations/freshbooks';

module('Integration | Component | app-components | tcpr-common | time-entries', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.moment = this.owner.lookup('service:moment');
		this.server.loadFixtures('problems');
		this.server.loadFixtures('requesters');
		stubCurrentUser();

		const mockProblem = await this.store.findRecord('problem', 1, { include: 'requester' });
		this.model = mockProblem;
		this.module = 'problem';
		this.permissions = { show: true, edit: true, disableActions: false };
	});

	hooks.afterEach(function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:store');
	});

	async function renderComponent() {
		await render(hbs`
			<AppComponents::TcprCommon::TimeEntries
				@model = {{this.model}}
				@page = {{this.page}}
				@module = {{this.module}}
				@permissions = {{this.permissions}}
			/>
		`);
	}

	const createMockData = (server, count) => {
		server.create('time-entry', { note: 'TIMER 1', executed_at: '2023-05-12T16:00:44+05:30', time_spent: '01:00:00' },
			'withAgent', 'asBillable');
		server.create('time-entry', { note: 'TIMER 2', executed_at: '2023-05-12T15:59:39+05:30', time_spent: '00:08:00' },
			'withAgent');
		server.create('time-entry', { note: 'TIMER 3', executed_at: '2023-05-11T15:48:28+05:30', time_spent: '01:40:00' },
			'withAgent', 'asBillable');

		count && server.createList('time-entry', count - 3, 'withAgent');
	};

	// 1.1 Basic Cases
	test('Check time entry accordion elements in empty state', async function (assert) {
		// Mock empty response
		this.server.get('/api/_/:moduleName/:entityId/time_entries', () => ({ "time_entries": [] }));
		this.model.totalTimeSpent = "00:00:00";

		await renderComponent();

		assert.ok(Page.hasAccordionIcon);
		assert.strictEqual(Page.accordionTitle, this.intl.t('fs.common.time_entries.title'), 'Empty state text is present, as expected');
		assert.strictEqual(Page.accordionTotalTimeSpent, '00h 00m', `Total time spent is shown as '00h 00m', as expected`);

		// Expand accordion
		await Page.toggleAccordion();

		assert.strictEqual(Page.accordionTotalTimeSpent, '00h 00m', `Total time spent is retained in the accordion trigger as '00h 00m', on accordion expansion`);
		assert.strictEqual(
			Page.accordionContent.emptyState.text,
			this.intl.t('fs.common.time_entries.empty_state_text') + this.intl.t('fs.modules.problem'),
			'Empty state text is present when accordion is expanded, as expected'
		);
		assert.strictEqual(
			Page.accordionContent.emptyState.addBtnText,
			this.intl.t('fs.common.time_entries.new_btn'),
			`'Add time' button is present, as expected`
		);
	});

	// 1.2
	test('Check time entry accordion in valid state (has no edit priv, so no action buttons)', async function (assert) {
		createMockData(this.server); // No timer running
		this.permissions = { show: true, edit: false };

		await renderComponent();
		const TOTAL_TIME_SPENT = '02h 48m';

		assert.ok(Page.hasAccordionIcon, '(Accordion collapsed) TIme entry icon present');
		assert.strictEqual(Page.accordionTitle, this.intl.t('fs.common.time_entries.title'),
			'(Accordion collapsed) Empty state text is present, as expected');
		assert.strictEqual(Page.accordionTotalTimeSpent, TOTAL_TIME_SPENT,
			`(Accordion collapsed) Total time spent is shown as '02h 48m', as expected`);

		// Expand accordion
		await Page.toggleAccordion();

		assert.notOk(Page.isAccordionTotalTimeSpentVisible,
			`(Accordion expanded) Total time spent present the accordion trigger is made hidden, on accordion expansion`);
		assert.strictEqual(Page.accordionContent.validState.totalTimeSection.label, this.intl.t('fs.common.time_entries.total_time_tracked'),
			`(Accordion expanded) Total time tracked text is present`);
		assert.strictEqual(Page.accordionContent.validState.totalTimeSection.value, TOTAL_TIME_SPENT, `(Accordion expanded) Total time spent is '${TOTAL_TIME_SPENT}', as expected `);
		assert.ok(Page.accordionContent.validState.totalTimeSection.hasAddBtn, `(Accordion expanded) Add btn is present, as expected`);

		assert.strictEqual(Page.accordionContent.validState.list.count, 3, '(Accordion expanded) Total of 3 time entry cards are present');

		const EXPECTED = [
			{
				totalTimeSpent: '01h 00m',
				hasBillableTag: true, // Billable
				hasActionBtns: false,
				hasAgentAvatar: true,
				agentName: 'Test Agent',
				executedOn: 'Fri, 12 May 2023 10:30 AM',
				note: 'TIMER 1',
			},
			{
				totalTimeSpent: '00h 08m',
				hasBillableTag: false, // Not Billable
				hasActionBtns: false,
				hasAgentAvatar: true,
				agentName: 'Test Agent',
				executedOn: 'Fri, 12 May 2023 10:29 AM',
				note: 'TIMER 2',
			},
			{
				totalTimeSpent: '01h 40m',
				hasBillableTag: true, // Billable
				hasActionBtns: false,
				hasAgentAvatar: true,
				agentName: 'Test Agent',
				executedOn: 'Thu, 11 May 2023 10:18 AM',
				note: 'TIMER 3',
			},
		];

		const toSentence = (str) => str.split(/\.?(?=[A-Z])/).join(' ');

		// Generates 3 * 8 dynamic assertions
		EXPECTED.forEach((timeEntry, i) => {
			let key, value;

			// Card i
			for ([key, value] of Object.entries(timeEntry)) {
				value = (key === 'executedOn') ? `${this.intl.t('fs.common.started_at')} ${value}` : value;
				assert.strictEqual(
					Page.accordionContent.validState.list.cards.objectAt(i)[key],
					value,
					`(Accordion expanded) (Card ${i + 1}) ${toSentence(key)} is ${value}, as expected`
				);
			}
		});
	});

	// 1.3
	test('Check time entry accordion in valid state (action buttons presence + running state)', async function (assert) {

		createMockData(this.server, 35);

		await renderComponent();
		await Page.toggleAccordion();

		// Page 1
		let initialCount = Page.accordionContent.validState.list.count;
		assert.strictEqual(initialCount, 30,
			'(Acc. expanded) Total of 30 time entry cards are present in page 1 load');
		assert.strictEqual(Page.accordionContent.validState.list.isInfinityLoaderVisible, true, 'Has loader present');

		//Following assertion are intermittently failing. They have been commented for now and
		// will be resolved by Adapt IT for next intake (Jan 11 2023)

		// Scroll to loader and trigger load more (page 2)
		// find('.infinity-loader')?.scrollIntoView();
		// await waitUntil(() => Page.accordionContent.validState.list.count > initialCount, { timeout: 5000 });
		// await settled();

		// Page 1 + 2
		// assert.strictEqual(Page.accordionContent.validState.list.count, 35,
		// 	'(Acc. expanded) Total of 35 time entry cards are present in page 1 & 2 load');

		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).isRunning, false,
			'(Acc. expanded) Timer is not in running state, as expected');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).hasActionBtns, true,
		'(Acc. expanded) Card has action buttons, since the user the edit scope');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).numActionBtns, 3,
			'(Acc. expanded) (Time_running = false) Card has 3 action buttons');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasStopBtn, false,
		'(Acc. expanded) (Time_running = false) Stop button is not present in the card');

		// Mock response to have one timer entry in running state
		this.store.unloadAll('time-entry');
		this.server.db.timeEntries.remove();
		this.server.create('time-entry', { note: 'TIMER 1', executed_at: '2023-05-12T16:00:44+05:30', time_spent: '01:00:00' }, 'withTimerRunning', 'withAgent', 'asBillable');
		this.server.get(
			'/api/_/:moduleName/:entityId/time_entries',
			() => ({ 'time_entries': this.server.db.timeEntries.where({note: 'TIMER 1'}) })
		);

		// 1 timer running
		await renderComponent();
		await Page.toggleAccordion();

		assert.strictEqual(Page.accordionContent.validState.list.count, 1, '(Acc. expanded) Total of 1 time entry card is present');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).isRunning, true,
			'(Acc. expanded) Timer is in running state, as expected');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).hasActionBtns, true,
			'(Acc. expanded) Card has action buttons, since the user the edit scope');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).numActionBtns, 2,
			'(Acc. expanded) (Time_running = true) Card has only 2 action buttons');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasStopBtn, true,
			'(Acc. expanded) (Time_running = true) Stop button is present in the card');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasStartBtn, false,
			'(Acc. expanded) (Time_running = true) Start button is not present in the card');
	});

	// 2.1 Actions - Delete
	test(`Check time entry accordion 'Delete' action`, async function (assert) {
		createMockData(this.server);

		// Expand accordion
		await renderComponent();
		await Page.toggleAccordion();

		const INITIAL_TOTAL_TIME_SPENT = '02h 48m';
		const FINAL_TOTAL_TIME_SPENT = '01h 48m';

		assert.strictEqual(Page.accordionContent.validState.totalTimeSection.value, INITIAL_TOTAL_TIME_SPENT,
			`(Acc. expanded) Total time spent is '${INITIAL_TOTAL_TIME_SPENT}', as expected `);
		assert.strictEqual(Page.accordionContent.validState.list.count, 3,
			'(Acc. expanded) Total of 3 time entry cards are present');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).hasActionBtns, true,
			'(Acc. expanded) First Card has action buttons');

		// 'Delete' action in first card, makes confirmation modal visible
		await Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.clickDelete();

		assert.strictEqual(Page.accordionContent.validState.deleteConfirmationModal.isVisible, true,
			'Delete confirmation modal is visible, on delete button click, as expected');
		assert.strictEqual(Page.accordionContent.validState.deleteConfirmationModal.text,
			this.intl.t('fs.common.time_entries.delete_confirm_text'),
			'Delete confirmation modal text is present, as expected');

		// Delete confirmation, performs delete and removes the card from accordion
		await Page.accordionContent.validState.deleteConfirmationModal.clickDeleteBtn(); // 2h:48m - 1h:00m

		assert.strictEqual(Page.accordionContent.validState.list.count, 2,
			'(Acc. expanded) Total of only 2 time entry cards are present, after deletion of 1, in the accordion');
		assert.strictEqual(Page.accordionContent.validState.totalTimeSection.value, FINAL_TOTAL_TIME_SPENT,
				`(Acc. expanded) Now the updated Total time spent is '${FINAL_TOTAL_TIME_SPENT}', as expected `);

		// Collapse accordion, check time text
		await Page.toggleAccordion();

		assert.strictEqual(Page.accordionTotalTimeSpent, FINAL_TOTAL_TIME_SPENT,
			`(Accordion collapsed) Updated Total time spent is shown in the accordion trigger as '${FINAL_TOTAL_TIME_SPENT}', after collapse, as expected`);
	});

	// 2.2 Actions - Start/stop
	test(`Check time entry accordion 'Start/Stop' action`, async function (assert) {

		this.server.createList('time-entry', 1, { note: 'Timer 1' }, 'withAgent', 'asBillable');

		// Expand accordion
		await renderComponent();
		await Page.toggleAccordion();

		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).isRunning, false,
			'(Acc. expanded) (Before START btn click) Timer is not in running state on load, as expected');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).hasBillableTag, true,
			'(Acc. expanded) -- Billable tag is present for a billable time-entry, as expected');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasStartBtn, true,
			'(Acc. expanded) -- Start button is present in the card');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasDeleteBtn, true,
			'(Acc. expanded) -- Delete button is present in the card');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasStopBtn, false,
			'(Acc. expanded) -- Stop button is not present in the card');

		// 'Start' action in the card
		await Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.clickStart();

		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).isRunning, true,
			'(Acc. expanded) (After START btn click) Timer is in running state now, as expected');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).hasBillableTag, true,
			'(Acc. expanded) -- Billable tag is retained in the card, as expected');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasStartBtn, false,
			'(Acc. expanded) -- Start button is removed from the card');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasStopBtn, true,
			'(Acc. expanded) -- Stop button is now present in the card');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasDeleteBtn, true,
			'(Acc. expanded) -- Delete button is retained in the card');

		// 'Stop' action in the card
		await Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.clickStop();

		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).isRunning, false,
			'(Acc. expanded) (After STOP btn click) Timer is not in running state now, as expected');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).hasBillableTag, true,
			'(Acc. expanded) -- Billable tag is retained in the card, as expected');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasStartBtn, true,
			'(Acc. expanded) -- Start button is present from the card');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasStopBtn, false,
			'(Acc. expanded) -- Stop button is removed from the card');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasDeleteBtn, true,
			'(Acc. expanded) -- Delete button is retained in the card');
	});

	// 2.3 Action - Edit
	test(`Check time entry accordion 'Edit' action`, async function (assert) {

		this.server.createList('time-entry', 1, { note: 'TIMER 1' }, 'withAgent', 'asBillable');

		// Expand accordion
		await renderComponent();
		await Page.toggleAccordion();

		// Card (Verify old value of props, to be edited next)
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).note, 'TIMER 1');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).hasBillableTag,true);

		// 'Edit' action in the card
		await Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.clickEdit();

		// Edit side modal - check prefilled values
		assert.strictEqual(Page.accordionContent.validState.formModal.isVisible, true,
			'(Form Modal) Form modal is visible, on edit button click, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.title, this.intl.t('fs.common.time_entries.edit_title'),
			' -- Modal title is present, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.isTaskFieldVisible, false,
			' -- Task dropdown is not present in edit form, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.agentDdValue, 'Test Agent',
			' -- Agent dropdown is prefilled, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.agentDdDisabledState, 'true',
			'	 -- Agent dropdown is in disabled state, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.hoursValue, '01:00',
			' -- Time spent text value is prefilled, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.isBillableCbChecked, true,
			' -- Billable checkbox is checked, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.isCustomCbChecked, false,
				' -- Custom checkbox is not checked, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.noteValue, 'TIMER 1',
			' -- Note value is prefilled, as expected');

		// Perform edit on fields
		await Page.accordionContent.validState.formModal.form.fillNote('TIMER 1.1'); // Update Note
		await Page.accordionContent.validState.formModal.form.clickBillableCb(); 		 // uncheck 'Billable' checkbox
		await Page.accordionContent.validState.formModal.form.clickCustomCb(); 			 // check, mandatory custom field checkbox

		// Submit
		await Page.accordionContent.validState.formModal.form.clickSubmit();

		// Re-verify card elements to have new values
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).note, 'TIMER 1.1',
			'(Card) New note value is updated in the card, after save, as expected');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).hasBillableTag, false,
			' -- Billable tag is not present, as expected');

		// 'Edit' action in the card
		await Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.clickEdit();

		assert.strictEqual(Page.accordionContent.validState.formModal.form.noteValue, 'TIMER 1.1',
			'(Form Modal) New note value is prefilled, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.isBillableCbChecked, false,
			' -- Billable checkbox is not checked, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.isCustomCbChecked, true,
			' -- Custom checkbox is checked, as expected');
	});

	// 2.4 Action - Add Time
	test(`Check time entry accordion 'Add Time' action`, async function (assert) {

		// Mock empty response
		this.server.get('/api/_/:moduleName/:entityId/time_entries', () => ({ "time_entries": [] }));
		this.model.totalTimeSpent = "00:00:00";

		await renderComponent();

		// Empty state
		assert.ok(Page.hasAccordionIcon);
		assert.strictEqual(Page.accordionTitle, this.intl.t('fs.common.time_entries.title'),
			'Empty state text is present, as expected');
		assert.strictEqual(Page.accordionTotalTimeSpent, '00h 00m',
			`Total time spent is shown as '00h 00m', as expected`);

		// Expand accordion
		await Page.toggleAccordion();

		// 'Add Time' action in the card
		await Page.accordionContent.emptyState.clickAddBtn();

		const CURRENT_DATE = this.moment.moment(new Date()).format('DD MMM, YYYY');
		this.server.loadFixtures('tasks');

		// AddTime side modal - check prefilled values
		assert.strictEqual(Page.accordionContent.validState.formModal.isVisible, true,
			'(Form Modal) Form modal is visible, on Add Time button click, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.title, this.intl.t('fs.common.time_entries.new_btn'),
			' -- Modal title is present, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.isTaskFieldVisible, true,
			' -- Task dropdown is present in the add form, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.agentDdValue, `Support Man (${this.intl.t('fs.common.me')})`,
			' -- Agent dropdown is prefilled with Me, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.isBillableCbChecked, true,
			' -- Billable checkbox is prefilled with checked state, as expected');
		assert.strictEqual(Page.accordionContent.validState.formModal.form.executedAtDateValue, CURRENT_DATE,
			` -- On date field is prefilled with today's date, as expected`);

		// Attempt fake Submit to check mandatory field validations
		await Page.accordionContent.validState.formModal.form.clickSubmit();

		// Assert validation failures
		assert.ok(Page.accordionContent.validState.formModal.form.hasCustomCbFieldError.length > 0,
			' (On Submit click) Mandatory field validation error is thrown in Custom Checkbox field, as expected'
		);

		// Fill form fields
		await Page.accordionContent.validState.formModal.form.clickTaskDd();
		await Page.accordionContent.validState.formModal.form.selectFirstChoiceFromTaskDd(); // Select task
		await Page.accordionContent.validState.formModal.form.fillHours('10:10'); // Fill time spent hours
		await Page.accordionContent.validState.formModal.form.fillNote('TIMER X'); // Update note
		await Page.accordionContent.validState.formModal.form.clickCustomCb(); // Check, mandatory custom check box

		assert.strictEqual(Page.accordionContent.validState.formModal.form.hasCustomCbFieldError.length, 0,
			`Mandatory field error cleared from Custom Checkbox, on selection change`);

		// Perform Submit
		await Page.accordionContent.validState.formModal.form.clickSubmit();

		assert.strictEqual(Page.accordionContent.validState.formModal.isVisible, false,
			'(After create) Form modal is collapsed after Submit, as expected');

		const CREATED_TOTAL_TIME_SPENT = '10h 10m';

		// Verify card state
		assert.strictEqual(Page.accordionContent.validState.list.count, 1,
			'(Acc. expanded) -- 1 time entry card is present');
		assert.strictEqual(Page.accordionContent.validState.totalTimeSection.value, CREATED_TOTAL_TIME_SPENT,
			` -- Total time spent is '${CREATED_TOTAL_TIME_SPENT}', as expected `);
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).isRunning, true,
			' --  Timer is in running state, as expected');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).hasBillableTag, true,
			' --  Billable tag is present, as expected');

		await Page.toggleAccordion();

		assert.strictEqual(Page.accordionTotalTimeSpent, CREATED_TOTAL_TIME_SPENT,
				`(Acc. collapsed) (After create) Total time spent is shown as ${CREATED_TOTAL_TIME_SPENT}, as expected`);
	});

	// 3. Archived parent model (Read-only)
	test(`Check time entry accordion when the parent model is in archived state`, async function(assert){
		this.server.create('ticket', 'asArchived')
		this.model = await this.store.findRecord('ticket', 1);
		this.module = 'ticket';
		this.permissions = { show: true, edit: true, disableActions: this.model.archived };
		createMockData(this.server);

		await renderComponent();
		await Page.toggleAccordion();

		// Card
		assert.strictEqual(Page.accordionContent.validState.totalTimeSection.hasAddBtn, true,
			`(Acc. expanded) (Model=archived) Add btn is present`);
		assert.strictEqual(Page.accordionContent.validState.totalTimeSection.isAddBtnDisabled, 'disabled',
			` -- Add btn is disabled, as expected`);
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).numActionBtns, 1,
		' -- One action button is present in each card');
		assert.strictEqual(Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.hasViewDetailsBtn, true,
		' -- Action btn = View details');

		await Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.clickViewDetailsBtn();

		// Modal form
		assert.strictEqual(Page.accordionContent.validState.formModal.isVisible, true,
			'(Form Modal) Form modal is visible, on View Details button click, as expected');

		const numTotalFields = Page.accordionContent.validState.formModal.form.numAllFields;
		const formElementTypes = ['Inputs', 'Textarea', 'Dropdowns'];
		const numDisabledFields = formElementTypes
			.map((type) => Page.accordionContent.validState.formModal.form[`numDisabled${type}`])
			.reduce((sum, count) => { sum += count; return sum; }, 0);

		assert.strictEqual(numTotalFields, numDisabledFields,
			` -- All ${numTotalFields} fields in the form are disabled, as expected`);
	});

	//Time Entry Apps

	async function testWorkflow(assert, { appName, timeEntryId, editDropdown, dropdownCreateInteractions, dropdownEditInteractions }) {
		stubCurrentUser();
		this.server.loadFixtures("tickets");
		this.server.create('time-entry', { id: timeEntryId }, 'withAgent');
		const nativeAppService = this.owner.lookup('service:native-integration');
		nativeAppService.installedApps = [appName, 'jira'];

		const mockTicket = await this.store.findRecord('ticket', 375, { include: 'requester, responder' });
		this.model = mockTicket
		this.module = 'ticket';
		this.permissions = { show: true, edit: true, disableActions: false };

		this.model.timerActiveAgents = [];
		this.server.get('/api/_/:moduleName/:entityId/time_entries', () => ({ "time_entries": [] }));
		this.model.totalTimeSpent = "00:00:00";
		const successFlash = spyFlashMessage('success');
		await renderComponent();

		await Page.toggleAccordion();

		await Page.accordionContent.emptyState.clickAddBtn();

		this.server.loadFixtures('tasks');

		// Fill form fields
		await Page.accordionContent.validState.formModal.form.clickTaskDd();
		await Page.accordionContent.validState.formModal.form.selectFirstChoiceFromTaskDd(); // Select task
		await Page.accordionContent.validState.formModal.form.fillHours('10:10'); // Fill time spent hours
		await Page.accordionContent.validState.formModal.form.fillNote('TIMER X'); // Update note
		await Page.accordionContent.validState.formModal.form.clickCustomCb(); // Check, mandatory custom check box
		// await click('.ember-modal-dialog.time-entry-form-modal .time-entry-form [data-test-field-name="agentId"] .ember-basic-dropdown-trigger');
		// await click('[data-option-index="1"]');

		//Fill app data
		await dropdownCreateInteractions();

		// Perform Submit
		await Page.accordionContent.validState.formModal.form.clickSubmit();
		assert.ok(successFlash.calledOnce);

		assert.dom('[data-test-id="time-spent-value"]').exists();

		await Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.clickStop();

		//Edit action
		await Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.clickEdit();
		await Page.accordionContent.validState.formModal.form.fillNote('TIMER Y');
		if (editDropdown) {
			await dropdownEditInteractions();
		}

		await Page.accordionContent.validState.formModal.form.clickSubmit();

	}

	test('Quickbooks create, update action', async function (assert) {
		assert.expect(2);
		await testWorkflow.bind(this)(assert, {
			appName: 'quickbooks',
			timeEntryId: 12,
			editDropdown: true,
			dropdownCreateInteractions: async () => {
				await quickbooksPage.openEmpDropdown();
				await quickbooksPage.selectEmpFromDropdown();

				await quickbooksPage.openCustomerDropdown();
				await quickbooksPage.selectCustomerFromDropdown();

				await quickbooksPage.openServiceDropdown();
				await quickbooksPage.selectServiceFromDropdown();
			},

			dropdownEditInteractions: async () => {
				await quickbooksPage.openServiceDropdown();
				await quickbooksPage.selectServiceFromDropdown();
			},

		});
	});

	test('Harvest create, update, action', async function (assert) {
		assert.expect(2);
		await testWorkflow.bind(this)(assert, {
			appName: 'harvest',
			timeEntryId: 27004443870,
			editDropdown: false,
			dropdownCreateInteractions: async () => {
				await harvestPage.openClientDropdown();
				await harvestPage.selectClientFromDropdown();

				await harvestPage.openProjectDropdown();
				await harvestPage.selectProjectFromDropdown();
			}
		});
	});

	test('Harvest delete action', async function (assert) {
		this.server.loadFixtures("tickets");
		this.server.create('time-entry', { id: 27004443871 }, 'withAgent');
		const nativeAppService = this.owner.lookup('service:native-integration');
		nativeAppService.installedApps = ['harvest', 'jira'];

		const mockTicket = await this.store.findRecord('ticket', 375, { include: 'requester, responder' });
		this.model = mockTicket
		this.module = 'ticket';
		this.model.timerActiveAgents = []
		this.permissions = { show: true, edit: true, disableActions: false };
		// Expand accordion
		await renderComponent();
		await Page.toggleAccordion();
		assert.dom('[data-test-id="time-spent-value"]').exists();
		// //Delete action

		await Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.clickDelete();
		await Page.accordionContent.validState.deleteConfirmationModal.clickDeleteBtn();
	});

	test('quickbooks delete action', async function (assert) {
		this.server.loadFixtures("tickets");
		this.server.create('time-entry', { id: 13 }, 'withAgent');
		const nativeAppService = this.owner.lookup('service:native-integration');
		nativeAppService.installedApps = ['quickbooks', 'jira'];

		const mockTicket = await this.store.findRecord('ticket', 375, { include: 'requester, responder' });
		this.model = mockTicket
		this.module = 'ticket';
		this.model.timerActiveAgents = []
		this.permissions = { show: true, edit: true, disableActions: false };
		// Expand accordion
		await renderComponent();
		await Page.toggleAccordion();
		assert.dom('[data-test-id="time-spent-value"]').exists();
		// //Delete action

		await Page.accordionContent.validState.list.cards.objectAt(0).actionBtns.clickDelete();
		await Page.accordionContent.validState.deleteConfirmationModal.clickDeleteBtn();
	});

	skip('Freshbooks create, update action', async function (assert) {
		await testWorkflow.bind(this)(assert, {
			appName: 'freshbooks',
			timeEntryId: 12,
			editDropdown: false,
			dropdownCreateInteractions: async () => {
				await freshbookPage.openStaffDropdown();
				await freshbookPage.selectStaffFromDropdown();


				await freshbookPage.openClientDropdown();
				await freshbookPage.selectClientFromDropdown();


				await freshbookPage.openProjectDropdown();
				await freshbookPage.selectProjectFromDropdown();

				await freshbookPage.openTaskDropdown();
				await freshbookPage.selectTaskFromDropdown();
			}
		});
	});

	test('MKP: Billable fields should be unchecked using marketplace api', async function (assert) {
		this.module = 'ticket';
		this.page = 'ticket';
		this.server.get('/api/_/:moduleName/:entityId/time_entries', () => ({ "time_entries": [] }));
		await renderComponent();

		this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');
		this.interfaceApi.defaultApps({options: {id: 'makeNonBillable'}}, 'ticket');

		await Page.toggleAccordion();
		await Page.accordionContent.emptyState.clickAddBtn();
		this.server.loadFixtures('tasks');

		assert.notOk(Page.accordionContent.validState.formModal.form.isBillableCbChecked, 'Billable checkbox should be unchecked, as expected');
	});

	test('MKP: Toggle timer using marketplace interface api', async function (assert) {
		this.server.createList('time-entry', 1, { note: 'Timer 1' }, 'withAgent', 'asBillable');

		this.page = 'ticket'
		this.module = 'ticket';

		await renderComponent();

		this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');
		this.interfaceApi.toggle({options: {id: 'timer', value: "1"}}, 'ticket');
		await Page.toggleAccordion();

		assert.ok(Page.accordionContent.validState.list.cards.objectAt(0).isRunning, 'Timer is in running state on load using mkp api, as expected');
	});

	test('MKP: Start timer using marketplace interface api', async function (assert) {
		this.server.create('ticket');
		this.model = await this.store.findRecord('ticket', 1);
		await this.server.createList('time-entry', 2, { note: 'Timer 1' }, 'withAgent', 'asBillable');

		this.page = 'ticket'
		this.module = 'ticket';

		this.interfaceApi = this.owner.lookup('service:marketplace-interface-api');

		await renderComponent();
		await this.interfaceApi.start({options: {id: 'timer', value: { agent: "1", billable: true, note: "Timer 2" }}}, 'ticket');
		await settled();
		await Page.toggleAccordion();

		assert.strictEqual(Page.accordionContent.validState.list.count, 3, 'New time entry is created using mkp api');
	});
});
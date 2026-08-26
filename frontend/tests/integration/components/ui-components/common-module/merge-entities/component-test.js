import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { set, setProperties } from '@ember/object';
import { A } from '@ember/array';
import { render, waitFor, waitUntil, click, typeIn } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupIntl, t } from 'ember-intl/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import { clickable, fillable, create, collection, blurrable, text, hasClass, isVisible } from 'ember-cli-page-object';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';

const mergeEntitiesModal = create({
	backToSelection: clickable('.back-to-selection-view'),
	entities: collection('.selected-entities-view .entity-row', {
		removeEntity: clickable('.remove-entity'),
		markAsPrimaryEntity: clickable('.toggle-entity-primary'),
		subject: text('.entity-subject'),
	}),
	workspaceErrorBanner: text('[data-test-id="fs-alert-id"] .content'),
	searchEntities: collection('#entity-search-input-wrapper .entity-row', {
		addEntity: clickable('.add-entity'),
		subject: text('.entity-subject'),
	}),
	mergeEntities: collection('.merge-entities-view .entity-row', {
		subject: text('.entity-subject'),
	}),
	searchEntity: fillable('.entity-search-input'),
	clearSearchResults: clickable('.search-clear'),
	canMerge: clickable('[data-test-id="btn-can-merge"]'),
	isMergeDisabled: hasClass('disabled', '[data-test-id="btn-can-merge"]'),
	confirmMerge: clickable('[data-test-id="btn-confirm-merge"]'),
	mergeViewContainer:  '.merge-entities-view' ,
	searchDropdownContent: '#entity-search-input-wrapper .ember-basic-dropdown-content',
	xssImageTagPresent: isVisible('img[src=x]'),
	primaryNote: {
		edit: clickable('[data-test-id="edit-primary-note"]'),
		description: fillable('.froala-editor-container .fr-element'),
		focusOut: blurrable('.froala-editor-container .fr-element'),
		save: clickable('[data-test-id="save-primary-note"]'),
		cancel: clickable('[data-test-id="cancel-primary-note"]')
	},
	secondaryNote: {
		edit: clickable('[data-test-id="edit-secondary-note"]'),
		description: fillable('.froala-editor-container .fr-element'),
		focusOut: blurrable('.froala-editor-container .fr-element'),
		save: clickable('[data-test-id="save-secondary-note"]'),
		cancel: clickable('[data-test-id="cancel-secondary-note"]')
	}
});

const MOCK_DATA = {
	primaryNote: 'hello',
	secondaryNote: 'world',
	selectId: 1
};

const getConfig = (tickets, start, end) => {
	return {
		moduleConfig: {
			module: 'ticket',
			modulePlural: 'tickets',
			showPageUrl: `/a/tickets/%@`,
			API: {
				canMerge: 'merge_tickets/merge',
				confirmMerge: 'merge_tickets/complete_merge'
			}
		},
		mergeSuccessCallback: () => {},
		resetSelectedEntities: () => {},
		updateModal: (...params) => set(this, params[0], params[1]),
		mergeEntitiesModal: true,
		selectedRows: A(tickets.slice(start, end)),
		mergeSearchEntities: [
			{
				id: 'subject',
				name: 'Subject',
				url: 'search/tickets/filter/subject',
				placeholder: 'fs.tickets.merge.placeholders.subject'
			},
			{
				id: 'display_id',
				name: 'Id',
				url: 'search/tickets/filter/display_id',
				placeholder: 'fs.tickets.merge.placeholders.display_id'
			}
		]
	}
};

const renderComponent = async () => {
	await render(hbs`
	<UiComponents::CommonModule::MergeEntities
		@config                = {{this.moduleConfig}}
		@callback              = {{fn this.mergeSuccessCallback}}
		@updateModal           = {{fn this.updateModal}}
		@toggleModal           = {{this.mergeEntitiesModal}}
		@searchEntities        = {{this.mergeSearchEntities}}
		@selectedEntities      = {{selectedRows}}
		@resetSelectedEntities = {{this.resetSelectedEntities}} />
`);
};

const renderComponentWithClientsError = async () => {
	await render(hbs`
		<UiComponents::CommonModule::MergeEntities
			@config                = {{this.moduleConfig}}
			@callback              = {{fn this.mergeSuccessCallback}}
			@updateModal           = {{fn this.updateModal}}
			@toggleModal           = {{this.mergeEntitiesModal}}
			@searchEntities        = {{this.mergeSearchEntities}}
			@selectedEntities      = {{selectedRows}}
			@resetSelectedEntities = {{this.resetSelectedEntities}} />
	`);
	};

module('Integration | Component | ui-components/common-module/merge-entities', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);
	setupFroalaEditor(hooks);
	setupIntl(hooks);

	hooks.beforeEach(function() {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
		this.server.loadFixtures('tickets');

		set(this, 'store', this.owner.lookup('service:store'));
	});

	test('Should merge 1 target & 1 source entitiy', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const tickets = await this.store.query('ticket', { page: 1 });

		setProperties(this, getConfig.call(this, tickets, 0, 2));

		await renderComponent();

		await mergeEntitiesModal.canMerge();
		await waitFor('.merge-entities-view', { timeout: 1000 });
		await mergeEntitiesModal.backToSelection();
		await mergeEntitiesModal.canMerge();
		await waitFor('.merge-entities-view', { timeout: 1000 });
		await mergeEntitiesModal.confirmMerge();

		assert.ok(successFlash.calledOnce);
	});

	test('Should merge 1 target & 2 source entities', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const tickets = await this.store.query('ticket', { page: 1 });

		setProperties(this, getConfig.call(this, tickets, 0, 3));

		await renderComponent();
		await mergeEntitiesModal.canMerge();
		await waitFor('.merge-entities-view', { timeout: 1000 });
		await mergeEntitiesModal.confirmMerge();

		assert.ok(successFlash.calledOnce);
	});

	test('Should merge 1 target & 3 source entities, but reject 1 source entitity', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const tickets = await this.store.query('ticket', { page: 1 });

		setProperties(this, getConfig.call(this, tickets, 0, 4));

		await renderComponent();
		await mergeEntitiesModal.canMerge();
		await waitFor('.merge-entities-view', { timeout: 1000 });
		await mergeEntitiesModal.confirmMerge();

		assert.ok(successFlash.calledOnce);
	});

	test('Should accept target, but reject all source', async function(assert) {
		const errorFlash = spyFlashMessage('danger');
		const tickets = await this.store.query('ticket', { page: 1 });

		setProperties(this, getConfig.call(this, tickets, 0, 5));

		await renderComponent();
		await mergeEntitiesModal.canMerge();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should reject target, but accept all source', async function(assert) {
		const errorFlash = spyFlashMessage('danger');
		const tickets = await this.store.query('ticket', { page: 1 });

		setProperties(this, getConfig.call(this, tickets, 0, 6));

		await renderComponent();
		await mergeEntitiesModal.canMerge();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should reject target & reject all source entities', async function(assert) {
		const errorFlash = spyFlashMessage('danger');
		const tickets = await this.store.query('ticket', { page: 1 });

		setProperties(this, getConfig.call(this, tickets, 0, 7));

		await renderComponent();
		await mergeEntitiesModal.canMerge();

		assert.ok(errorFlash.calledTwice);
	});

	test('Should throw 500 error', async function(assert) {
		const errorFlash = spyFlashMessage('danger');
		const tickets = await this.store.query('ticket', { page: 1 });

		setProperties(this, getConfig.call(this, tickets, 0, 8));

		await renderComponent();
		await mergeEntitiesModal.canMerge();

		assert.ok(errorFlash.calledOnce);
	});

	test('Should perform search, add/remove 1 entity, add notes and perform merge', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const tickets = await this.store.query('ticket', { page: 1 });

		setProperties(this, getConfig.call(this, tickets, 0, 4));

		await renderComponent();
		// remove one entity
		await mergeEntitiesModal.entities.objectAt(1).removeEntity();
		await mergeEntitiesModal.entities.objectAt(2).removeEntity();
		// add an entity through search
		await FormFields.selectSingleByClassName('.entity-search-dropdown', MOCK_DATA.selectId);
		await mergeEntitiesModal.searchEntity('1');
		await waitFor('#entity-search-input-wrapper .ember-basic-dropdown-content', { timeout: 1000 });
		await mergeEntitiesModal.searchEntities.objectAt(0).addEntity();
		// mark added entity as primary
		await mergeEntitiesModal.clearSearchResults();
		await mergeEntitiesModal.entities.objectAt(mergeEntitiesModal.entities.length - 1).markAsPrimaryEntity();
		// check if merge possbile
		await mergeEntitiesModal.canMerge();
		await waitFor('.merge-entities-view', { timeout: 1000 });
		// add primary note
		await mergeEntitiesModal.primaryNote.edit();
		await waitFor('.froala-editor-container');
		await mergeEntitiesModal.primaryNote.description(MOCK_DATA.primaryNote);
		await mergeEntitiesModal.primaryNote.focusOut();
		await mergeEntitiesModal.primaryNote.save();

		//Cancel Primary Note
		await mergeEntitiesModal.primaryNote.edit();
		await waitFor('.froala-editor-container');
		await mergeEntitiesModal.primaryNote.description(MOCK_DATA.primaryNote);
		await mergeEntitiesModal.primaryNote.focusOut();
		await mergeEntitiesModal.primaryNote.cancel();

		// add secondary note
		await mergeEntitiesModal.secondaryNote.edit();
		await waitFor('.froala-editor-container');
		await mergeEntitiesModal.secondaryNote.description(MOCK_DATA.secondaryNote);
		await mergeEntitiesModal.secondaryNote.focusOut();
		await mergeEntitiesModal.secondaryNote.save();

		// Cancel secondary note
		await mergeEntitiesModal.secondaryNote.edit();
		await waitFor('.froala-editor-container');
		await mergeEntitiesModal.secondaryNote.description(MOCK_DATA.secondaryNote);
		await mergeEntitiesModal.secondaryNote.focusOut();
		await mergeEntitiesModal.secondaryNote.cancel();
		// confirm merge
		await mergeEntitiesModal.confirmMerge();
		assert.ok(successFlash.calledOnce);
	});

	test('Workspace related assertions', async function(assert) {
		this.server.get("/api/_/search/tickets/filter/subject", (schema, request) => {
			let { term } = request.queryParams || '';
			let results = schema.db.tickets.filter(ticket => {
				let subject = ticket.subject.toLowerCase();
				if (subject.includes(term.toLowerCase())) {
					ticket['workspace_id'] = 8;
					return true;
				}
			})
			return { results }
		});

		const TEST_ACCOUNT = {
			isMultiWorkspaceMode: true
		}
		stubCurrentAccount(TEST_ACCOUNT);
		await this.store.findAll('workspace');

		this.wsList = this.store.peekAll('workspace');
		let hrWorkspace = this.wsList.findBy('id', '8');
		set(hrWorkspace, 'workspaceLogo', null);
		set(hrWorkspace, 'workspace_logo', null);

		const tickets = await this.store.query('ticket', { page: 1 });

		tickets.forEach(ticket => {
			ticket.set('workspaceId', 8);
			ticket.set('workspace', hrWorkspace);
		});
		setProperties(this, getConfig.call(this, tickets, 0, 2));

		await renderComponent();

		assert.dom('[data-test-id="entity-selection-list"] [data-test-id="entity-item"]').exists({ count: 2 }, 'Selected tickets for merging is displayed');
		assert.dom('[data-test-id="entity-selection-list"] [data-test-id="entity-item"]:first-child .logo-name').containsText('HR', 'Ticket workspace name Prefix is shown');
		await typeIn('#entity-search-input-wrapper .entity-search-input', 'Deleted SR :');
		await waitFor('#entity-search-input-wrapper .ember-basic-dropdown-content', { timeout: 1000 });
		assert.dom('#entity-search-results .entity-row').exists({ count: 1 }, 'Filter ticket based on subject is shown');
		await click('#entity-search-results .entity-row .add-entity');
		assert.dom('[data-test-id="entity-selection-list"] [data-test-id="entity-item"]').exists({ count: 3 }, 'Ticket is added to the list for merge');

	});

	test('MSP_ENV: Should show error banner if tickets from different workspaces are passed in msp mode', async function(assert) {
		const tickets = await this.store.query('ticket', { page: 1 });

		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			msp: true
		});
		
		await this.store.findAll('workspace');

		// Setting different workspace ids for tickets to show error banner
		const ticketsArr = tickets.toArray();

		this.wsList = this.store.peekAll('workspace');
		let workspace1 = this.wsList.findBy('id', '8');
		let workspace2 = this.wsList.findBy('id', '9');

		ticketsArr[0].set('workspace', workspace1);
		ticketsArr[1].set('workspace', workspace2);
		ticketsArr[2].set('workspace', workspace1);

		setProperties(this, getConfig.call(this, tickets, 0, 3));

		await renderComponentWithClientsError();

		await mergeEntitiesModal.searchEntity('1');
		await waitFor('#entity-search-input-wrapper .ember-basic-dropdown-content', { timeout: 1000 });

		assert.equal(mergeEntitiesModal.workspaceErrorBanner, t('fs.tickets.errors.invalid_clients_merge'), 'Workspace error banner is shown');
	});

	test('MSP_ENV: Should disable submit button if no tickets are passed in msp mode', async function(assert) {

		setProperties(this, getConfig.call(this, [], 0, 1));

		stubCurrentAccount({
			isMultiWorkspaceMode: true,
			msp: true
		});

		await renderComponentWithClientsError();

		await mergeEntitiesModal.searchEntity('1');

		assert.ok(mergeEntitiesModal.isMergeDisabled,'Merge button is disabled as no tickets are passed');
	});

	test('XSS: Should escape malicious script in ticket subject during merge', async function(assert) {
		assert.expect(8);
		const XSS_PAYLOAD = '"><img src=x onerror=alert(document.cookie)>';
		
		// Create tickets with XSS payloads
		const ticket1 = this.server.create('ticket', 'withRequester', {
			subject: XSS_PAYLOAD,
			displayId: 9001
		});
		const ticket2= this.server.create('ticket', 'withRequester', {
			subject: `Test ticket ${XSS_PAYLOAD}`,
			displayId: 9002
		});
		const ticketsWithXSS = this.server.schema.db.tickets.where(ticket => [ticket1.id, ticket2.id].includes(ticket.id));

		setProperties(this, getConfig.call(this, A(ticketsWithXSS), 0, 2));

		// Test 1: Verify XSS payload is rendered as plain text in selection view
		await renderComponent();
		
		assert.ok(
			mergeEntitiesModal.entities.objectAt(0).subject.includes(XSS_PAYLOAD),
			'First ticket shows XSS payload as plain text in selection view'
		);
		assert.ok(
			mergeEntitiesModal.entities.objectAt(1).subject.includes(XSS_PAYLOAD),
			'Second ticket shows XSS payload as plain text in selection view'
		);
		assert.notOk(mergeEntitiesModal.xssImageTagPresent, 'No XSS img tag rendered in selection view');

		// Test 2: Verify XSS payload is escaped in search results
		await FormFields.selectSingleByClassName('.entity-search-dropdown', 1);
		await mergeEntitiesModal.searchEntity('ticket');
		await waitUntil(() => mergeEntitiesModal.searchEntities.length > 0, { timeout: 1000 });

		mergeEntitiesModal.searchEntities.toArray().forEach((result, index) => {
			assert.notOk(
				result.subject.includes('<img src=x'),
				`Search result ${index + 1}: HTML tags not rendered`
			);
		});

		// Test 3: Verify XSS payload is still escaped in merge view
		await mergeEntitiesModal.canMerge();
		await waitUntil(() => mergeEntitiesModal.mergeEntities.length > 0, { timeout: 1000 });
		assert.ok(
			mergeEntitiesModal.mergeEntities.objectAt(0).subject.includes(XSS_PAYLOAD),
			'First ticket shows XSS payload as plain text in merge view'
		);
		assert.ok(
			mergeEntitiesModal.mergeEntities.objectAt(1).subject.includes(XSS_PAYLOAD),
			'Second ticket shows XSS payload as plain text in merge view'
		);
		assert.notOk(mergeEntitiesModal.xssImageTagPresent, 'No XSS img tag rendered in merge view');
	});
});

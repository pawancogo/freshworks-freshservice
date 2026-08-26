import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { loc } from '@ember/string';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubFetch } from "freshservice/tests/lib/stub-fetch";
import { URLS } from 'freshservice/constants/ticket';
import ItemPage from 'freshservice/tests/pages/components/module-tickets/common/canned-response/item/item'
import { setupWindowMock } from 'ember-window-mock';
import window from 'ember-window-mock';

const MOCK_DATA = {
		cannedResponseFolderIds: [1, 2],
		cannedResponseDetailIds: [1, 2],
		recentCannedResponseIds: [new Date().getTime()], //just a random number;
		autocompleteSearchTerm: 'General',
		ticketId: 1
}

module('Integration | Component | module-tickets | common | canned-response | items', function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupWindowMock(hooks);
		setupSinonSandbox(hooks);
		setupTranslations(hooks);

		hooks.beforeEach(async function() {
			setProperties(this, {
				store: this.owner.lookup('service:store'),
				fetch: this.owner.lookup('service:fetch'),
				ticketsService: this.owner.lookup('service:tickets'),
				sinon: getSinonContext(),
			})
		});

		hooks.afterEach(async function() {
				this.ticketsService.cannedResponseIds = JSON.stringify([]);
		});

		test('Should fetch canned response and render elements', async function(assert) {
				const { canned_responses, meta: { editable_ids } } = await this.fetch.request(`canned_response_folders/${MOCK_DATA.cannedResponseFolderIds[0]}/canned_responses`);

				const updateSpy = this.sinon.spy();
				setProperties(this, {
						cannedResponseData: canned_responses,
						editableIds: editable_ids,
						update: updateSpy,
				});
				await render(
						hbs`<ModuleTickets::Common::CannedResponse::Item
								@cannedResponseData={{this.cannedResponseData}}
								@editableIds={{this.editableIds}}
								@update={{update}}
								@parseCannedResponsePlaceholders={{false}}
								@ticketId={{null}}
								@isMLSuggested={{false}}
								@dataTestId="folder-canned-items"
						/>`)

				assert.equal(ItemPage.folderCannedItems.length, canned_responses.length);
				const folderCannedItem = ItemPage.folderCannedItems.objectAt(0);
				assert.equal(folderCannedItem.title, canned_responses[0].title);
				assert.ok(folderCannedItem.addBtnVisible);

				assert.notOk(ItemPage.isDescriptionRichBodyVisible);
				assert.notOk(ItemPage.isAttachmentVisible);
		});

		test('Should fetch canned response and render elements with workspace name', async function(assert) {
			const { canned_responses, meta: { editable_ids } } = await this.fetch.request(`canned_response_folders/${MOCK_DATA.cannedResponseFolderIds[0]}/canned_responses`);

			const updateSpy = this.sinon.spy();
			setProperties(this, {
					cannedResponseData: canned_responses.map(response => ({ ...response, workspace: { name: 'Test Workspace' } })),
					editableIds: editable_ids,
					update: updateSpy,
			});
			await render(
					hbs`<ModuleTickets::Common::CannedResponse::Item
							@cannedResponseData={{this.cannedResponseData}}
							@editableIds={{this.editableIds}}
							@update={{update}}
							@parseCannedResponsePlaceholders={{false}}
							@ticketId={{null}}
							@isMLSuggested={{false}}
							@canShowWorkspaceName={{true}}
							@dataTestId="folder-canned-items"
					/>`)

			assert.equal(ItemPage.folderCannedItems.length, canned_responses.length);
			const folderCannedItem = ItemPage.folderCannedItems.objectAt(0);
			assert.equal(folderCannedItem.title, canned_responses[0].title);
			assert.ok(folderCannedItem.isWorkspaceVisible);
	});

		test('Should run diff urls in fetchAndInsertCannedResponse function on Add click', async function(assert) {
				const ticketId = MOCK_DATA.ticketId, clickItemIndex = 1;

				const { canned_responses, meta: { editable_ids } } = await this.fetch.request(`canned_response_folders/${MOCK_DATA.cannedResponseFolderIds[0]}/canned_responses`);
				const cannedResponseDetailMock = canned_responses[clickItemIndex];

				let fetchStub = stubFetch();
				const insertResponseUrls = [
						this.intl.formatMessage(URLS.CANNED_RESPONSE_FETCH_TICKET_DETAILS, { id: cannedResponseDetailMock.id, ticketId: +ticketId }),
						this.intl.formatMessage(URLS.CANNED_RESPONSE_FETCH_WITH_PARSE_PLACE_HOLDERS, { id: cannedResponseDetailMock.id, isNewTicket: true }),
						this.intl.formatMessage(URLS.CANNED_RESPONSE_SINGLE_FETCH, { id: cannedResponseDetailMock.id }),
				]
				insertResponseUrls.map((url) => fetchStub.withArgs(url).returns(Promise.resolve({ canned_response: cannedResponseDetailMock })));

				const updateSpy = this.sinon.spy();
				setProperties(this, {
						cannedResponseData: canned_responses,
						editableIds: editable_ids,
						update: updateSpy,
						parseCannedResponsePlaceholders: true,
						ticketId: ticketId,
				});

				await render(
						hbs`<ModuleTickets::Common::CannedResponse::Item
								@cannedResponseData={{this.cannedResponseData}}
								@editableIds={{this.editableIds}}
								@update={{this.update}}
								@parseCannedResponsePlaceholders={{this.parseCannedResponsePlaceholders}}
								@ticketId={{this.ticketId}}
								@isMLSuggested={{false}}
								@dataTestId="folder-canned-items"
						/>`)

				//ticket details page flow
				await ItemPage.folderCannedItems.objectAt(clickItemIndex).clickAddButton();
				assert.equal(fetchStub.callCount, 1);
				assert.equal(fetchStub.getCall(0).args[0], insertResponseUrls[0]);
				assert.equal(updateSpy.callCount, 1);

				//new ticket flow
				setProperties(this, {
					parseCannedResponsePlaceholders: true,
					ticketId: null
				});
				await ItemPage.folderCannedItems.objectAt(clickItemIndex).clickAddButton();
				assert.equal(fetchStub.callCount, 2);
				assert.deepEqual(fetchStub.getCall(1).args[0], insertResponseUrls[1]);
				assert.equal(updateSpy.callCount, 2);

				//bulk update case
				setProperties(this, {
					parseCannedResponsePlaceholders: false,
					ticketId: null
				});
				await ItemPage.folderCannedItems.objectAt(clickItemIndex).clickAddButton();
				assert.equal(fetchStub.callCount, 3);
				assert.equal(fetchStub.getCall(2).args[0], insertResponseUrls[2]);
				assert.equal(updateSpy.callCount, 3);
		});

		test('Should add itemId in localStorage on Add click', async function(assert) {
				const recentCannedResponseIds = [new Date().getTime()] //add just a random id;
				this.ticketsService.cannedResponseIds = JSON.stringify(recentCannedResponseIds);

				const { canned_responses, meta: { editable_ids } } = await this.fetch.request(`canned_response_folders/${MOCK_DATA.cannedResponseFolderIds[0]}/canned_responses`);
				const insertedCannedResponseId = canned_responses[0].id;

				const updateSpy = this.sinon.spy();
				setProperties(this, {
						cannedResponseData: canned_responses,
						editableIds: editable_ids,
						update: updateSpy,
						parseCannedResponsePlaceholders: false,
						ticketId: null,
				});

				await render(
						hbs`<ModuleTickets::Common::CannedResponse::Item
								@cannedResponseData={{this.cannedResponseData}}
								@editableIds={{this.editableIds}}
								@update={{this.update}}
								@parseCannedResponsePlaceholders={{this.parseCannedResponsePlaceholders}}
								@ticketId={{this.ticketId}}
								@isMLSuggested={{false}}
								@dataTestId="folder-canned-items"
						/>`)

				await ItemPage.folderCannedItems.objectAt(0).clickAddButton();

				const modifiedCannedResponseIdsInLocalStorage = Array.isArray(JSON.parse(this.ticketsService.cannedResponseIds))
					? JSON.parse(this.ticketsService.cannedResponseIds)
					: []
				assert.deepEqual(
						modifiedCannedResponseIdsInLocalStorage,
					[...recentCannedResponseIds, insertedCannedResponseId].sort()
				);
		});

		test('Should show danger icon with computed aria-label to header for item validation error', async function(assert) {
				const { canned_responses, meta: { editable_ids } } = await this.fetch.request(`canned_response_folders/${MOCK_DATA.cannedResponseFolderIds[0]}/canned_responses`);
				canned_responses[0].has_validation_errors = true;

				const updateSpy = this.sinon.spy();
				setProperties(this, {
						cannedResponseData: canned_responses,
						editableIds: editable_ids,
						update: updateSpy,
				});
				await render(
						hbs`<ModuleTickets::Common::CannedResponse::Item
								@cannedResponseData={{this.cannedResponseData}}
								@editableIds={{this.editableIds}}
								@update={{update}}
								@parseCannedResponsePlaceholders={{false}}
								@ticketId={{null}}
								@isMLSuggested={{false}}
								@dataTestId="folder-canned-items"
						/>`)

				const folderCannedItem = ItemPage.folderCannedItems.objectAt(0);
				assert.ok(folderCannedItem.isHeaderAlertVisible);
				assert.equal(
						folderCannedItem.getHeaderAlertAriaLabel,
						this.intl.t('fs.canned_responses.errors.placeholder_in_replies_with_privilege')
				)

				this.set('editableIds', []);
				assert.equal(
						folderCannedItem.getHeaderAlertAriaLabel,
						this.intl.t('fs.canned_responses.errors.placeholder_in_replies_without_privilege')
				)
		});

		test('Should open canned response edit page on header click for item validation error', async function(assert) {
				const { canned_responses, meta: { editable_ids } } = await this.fetch.request(`canned_response_folders/${MOCK_DATA.cannedResponseFolderIds[0]}/canned_responses`);
				canned_responses[0].has_validation_errors = true;

				window.open = (urlToOpen) => {
					assert.equal(urlToOpen,
							`${location.protocol}//${location.host}${loc(URLS.CANNED_RESPONSES_EDIT, [MOCK_DATA.cannedResponseFolderIds[0], canned_responses[0].id])}`);
				}
				const updateSpy = this.sinon.spy();
				setProperties(this, {
						cannedResponseData: canned_responses,
						editableIds: editable_ids,
						update: updateSpy,
				});
				await render(
						hbs`<ModuleTickets::Common::CannedResponse::Item
								@cannedResponseData={{this.cannedResponseData}}
								@editableIds={{this.editableIds}}
								@update={{update}}
								@parseCannedResponsePlaceholders={{false}}
								@ticketId={{null}}
								@isMLSuggested={{false}}
								@dataTestId="folder-canned-items"
						/>`)

				const folderCannedItem = ItemPage.folderCannedItems.objectAt(0);
				await folderCannedItem.clickItem();
		});
});

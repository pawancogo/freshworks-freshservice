import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Conversation from 'freshservice/tests/pages/components/module-tickets/conversation';
import AtMentionPage, { selectTemplate, setupGroupAgent, SELECTORS } from 'freshservice/tests/pages/components/module-tickets/at-mention';
import SolutionsModalPage from 'freshservice/tests/pages/components/app-components/tcpr-common/solution-modal';
import { module, test } from 'qunit';
import { fillIn } from '@ember/test-helpers';
import { A } from '@ember/array';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import window, { setupWindowMock } from 'ember-window-mock';
import { find, render, waitFor, waitUntil, triggerEvent, triggerKeyEvent } from '@ember/test-helpers';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import requesters from 'freshservice/mirage/fixtures/requesters';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTributejs } from 'freshservice/tests/lib/test-helpers/setup-tribute';
import { setupFroalaEditor } from 'freshservice/tests/lib/test-helpers/setup-froala-editor';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';


module('Integration | Component | module-tickets/details/conversation-actions/forward', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupFroalaEditor(hooks);
  setupTributejs(hooks);
  setupWindowMock(hooks);

  hooks.beforeEach(async function(){
    stubCurrentAccount({
      isSingleWsMode: true,
      isMultiWorkspaceMode: false
    });
    setupSinonSandbox(hooks);
    this.sinon = getSinonContext();
    stubCurrentUser(PLAY_GOD_USER);
    this.store = this.owner.lookup('service:store');
    this.server.loadFixtures("tickets");
    this.server.loadFixtures("email_configs");
    const mockTicket = await this.store.findRecord('ticket', 375);
    this.set('model', mockTicket);
    this.set('updateActionType', () => {});
    this.set('focusEditor', () => {});
    this.set('cancelAction', () => {});
    this.set('updateConversationList', () => {});
    this.set('savedForwardCc', []);

    // Open forward editor
    let forwardModel = this.store.createRecord('conversation', {});
    this.attachment = this.store.createRecord('attachment', {});
    forwardModel.set('attachments', A([this.attachment]));
    this.set('convoCreateSuccessCallback', () => {});
    this.set('forwardModel', forwardModel);
    this.set('uniqueId', this.model.id);
  });

	hooks.afterEach(function () {
		// Clean up mock
		delete window.WorkspaceStrategiesUtils;
	});

  async function renderForwardEditor() {
    await render(hbs`<ModuleTickets::Details::ConversationActions::Forward
          @ticketModel              = {{ this.model }}
          @updateActionType         = {{ this.updateActionType }}
          @cancelAction             = {{ this.cancelAction }}
          @savedForwardCc             = {{ this.savedForwardCc }}
          @focusEditor	            = {{ this.focusEditor}}
          @convoCreateSuccessCallback = {{this.convoCreateSuccessCallback}}
          @uniqueId					= {{this.uniqueId}}
          @savedForwardBcc             = {{ this.savedForwardBcc }}
          @forwardModel				= {{this.forwardModel}} />`);
  }

	test('error should be thrown when max limit reached for forward to field', async function(assert) {
		stubCurrentAccount({temp_features: ['itsm_at_mention_group']});
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });

		await renderForwardEditor();
		setupGroupAgent.apply(this, [3,3,{agent_count: 50}]);

		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@' + this.groupsData[0].name.slice(0, 3));
		let option = AtMentionPage.atMentionMenuGroups[0];
		await option.selectUser();
		triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		await waitUntil(function() {
			return find('.conversation-mention-item-spinner') === null
		}, { timeout: 3000 });

		assert.ok(Conversation.editorFields.limitReachedAlert, 'forward-to limit exceeded alert been shown');
	});

  test('clicking cc button should open cc field and add value', async function(assert) {

    await renderForwardEditor();

    await Conversation.editorFields.openCcField();
    await FormFields.autocompleteSelectMultiple("cc-field", 'admin', '0');

    assert.ok(Conversation.editorFields.ccField, 'cc field should be shown');
    assert.equal(Conversation.editorFields.hasCcValue, 1, 'cc field should have 1 value');
  });

  test('MSP_ENV: clicking cc button should open cc field and add call requester API with workspace_id query param', async function(assert) {
	const mockTicket = await this.store.findRecord('ticket', 341);
	window.WorkspaceStrategiesUtils = {
		getsearchVisiblityStrategy: function () {
			return 3;
		}
	}
    this.set('model', mockTicket);
	let requestHandlerStub = sinon.stub().returns({ results: requesters});
	this.server.get('/api/_/search/autocomplete/requesters', requestHandlerStub);
    await renderForwardEditor();
    await Conversation.editorFields.openCcField();
    await FormFields.autocompleteSelectMultiple("cc-field", 'admin', '0');
	let reqeustCall = requestHandlerStub.getCall(0).args[1];
    assert.ok(Conversation.editorFields.ccField, 'cc field should be shown');
    assert.equal(Conversation.editorFields.hasCcValue, 1, 'ccc field should have 1 value');
	assert.equal(reqeustCall.queryParams.include_workspaces, "true", 'should have include_workspaces=true in the queryParams');
	assert.equal(reqeustCall.queryParams.belongs_to_workspace_id, 8, 'should have belongs_to_workspace_id=8 in the queryParams');
  });

  test('clicking bcc button should open bcc field and add value', async function(assert) {

    await renderForwardEditor();

    await Conversation.editorFields.openBccField();
    await FormFields.autocompleteSelectMultiple("bcc-field", 'admin', '0');

    assert.ok(Conversation.editorFields.bccField, 'bcc field should be shown');
    assert.equal(Conversation.editorFields.hasBccValue, 1, 'bcc field should have 1 value');
  });

  test('clicking clear button should clear cc/bcc field value and hide cc/bcc field', async function(assert) {

    await renderForwardEditor();

    await Conversation.editorFields.openCcField();
    await FormFields.autocompleteSelectMultiple("cc-field", 'admin', '0');

    await Conversation.editorFields.openBccField();
    await FormFields.autocompleteSelectMultiple("bcc-field", 'support', '0');

    await Conversation.editorFields.clearCcField();
    await Conversation.editorFields.clearBccField();

    assert.notOk(Conversation.editorFields.ccField, 'cc field shouldnt be shown');
    assert.equal(Conversation.editorFields.hasCcValue, 0, 'cc field values should be cleared');

    assert.notOk(Conversation.editorFields.bccField, 'bcc field shouldnt be shown');
    assert.equal(Conversation.editorFields.hasBccValue, 0, 'bcc field values should be cleared');
  });

  // test('attach should list attach options if integration apps are enabled', async function(assert) {

  // });

  // test('should send forward after filling the form', async function(assert) {
  //   await FormFields.autocompleteSelectMultiple("from-field", 'test', '0');
  //   await FormFields.autocompleteSelectMultiple("to-field", 'andrea', '0');

  //   await Conversation.editorFields.openCcField();
  //   await FormFields.autocompleteSelectMultiple("cc-field", 'admin', '0');

  //   await Conversation.editorFields.openBccField();
  //   await FormFields.autocompleteSelectMultiple("bcc-field", 'support', '0');

  //   await Conversation.codeInsert.clickInsertCode();
	// 	assert.ok(Conversation.codeInsert.modalExists);

	// 	await Conversation.codeInsert.fillCode('<h1>hello world</h1>').submit();

	// 	await Conversation.codeInsert.viewCode();
	// 	assert.ok(Conversation.codeInsert.viewCodeActive);

	// 	await Conversation.codeInsert.viewCode();
	// 	assert.equal(Conversation.codeInsert.insertedCodeCount, 1);

	// 	await Conversation.editorFields.forwardSubmit();

  // });

  test('should close forward editor on clicking cancel button', async function(assert) {
    await renderForwardEditor();

    await Conversation.editorFields.forwardCancel();

    await render(hbs`<ModuleTickets::Details::ConversationActions
            @ticketModel={{this.model}}
            @updateConversationList = {{this.updateConversationList}} @page="ticket"/>`);

    assert.ok(Conversation.conversationActionsExists);
    assert.notOk(Conversation.conversationActions.forwardEditorExists, 'Forward editor shouldnt be shown once cancel is clicked');
  });

	test('should show @mention dropdown on typing @ in forward editor', async function(assert) {

		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderForwardEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@A');
		assert.ok(AtMentionPage.isDropdownVisible, 'at-mention dropdown should be visible')
	});

	test('on select the user from @mention dropdown, at-mentioned user should be added in the forward editor', async function(assert) {

		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderForwardEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@Support');
		let firstOption = AtMentionPage.atMentionMenuUsers[0];
		await firstOption.selectUser();
		await triggerEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup');
		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 1, 'at-mentioned user should added in editor');
		let atMentionedUser = AtMentionPage.mentionedUsersInEditor[0];
		assert.equal(atMentionedUser.taggedValue, '@Support Team');
		assert.equal(atMentionedUser.userIdDataAttribute, '1');
		assert.equal(atMentionedUser.userEmailDataAttribute, 'support@freshservice.com');
	});

	test('on select the user from @mention dropdown, at-mentioned user should be added cc fields in forward', async function(assert) {

		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderForwardEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@An');
		let option = AtMentionPage.atMentionMenuUsers[0];
		await option.selectUser();
		await triggerEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup');
		assert.equal(AtMentionPage.forwardCCFieldValues.length, 1, '1 at-mentioned user should preset in to fields');
		assert.equal(AtMentionPage.forwardCCFieldValues[0].text, 'Andrea FS <andrea@freshservice.com>', 'at-mention user details added in cc fields');
	});

	test('on select the group from @mention dropdown, at-mentioned group should be added in the editor', async function (assert) {
		stubCurrentAccount({temp_features: ['itsm_at_mention_group']});
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });

    await renderForwardEditor();
		setupGroupAgent.apply(this);

		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@' + this.groupsData[0].name.slice(0, 3));

		let option = AtMentionPage.atMentionMenuGroups[0];
		const item = this.groupsData.findBy('id', AtMentionPage.atMentionMenuGroups[0].id);
		assert.expect(item.agent_count + 9);

		assert.equal(AtMentionPage.atMentionMenuGroups[0].text, item.name);
		assert.equal(AtMentionPage.atMentionMenuGroups[0].email, this.intl.t('fs.common.at_mention_members', {
			count: item.agent_count
		}), 'option should match # of members');
		await option.selectUser();

		triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		assert.equal(AtMentionPage.mentionedGroupInEditor.length, 1, 'at-mentioned group should added in editor');

		assert.equal(AtMentionPage.forwardCCFieldValues.length, 1, 'Adding group to notify list');
		assert.equal(AtMentionPage.forwardCCFieldValues[0].text, `${item.name} (${this.intl.t('fs.common.at_mention_members', { count: item.agent_count })})`)
		let atMentionedUser = AtMentionPage.mentionedGroupInEditor[0];
		assert.equal(atMentionedUser.taggedValue, `@${item.name}`);
		assert.equal(atMentionedUser.groupIdDataAttribute, `${item.id}`);
		assert.equal(atMentionedUser.groupNameDataAttribute, item.name);

		await waitUntil(function() {
			return find('.ember-loader') === null
		}, { timeout: 3000 });
		assert.equal(AtMentionPage.forwardCCFieldValues.length, this.groupsData[0].agent_count, 'removed group and added agents email');

		for (let i = 0; i < item.agent_count; i++) {
			assert.equal(AtMentionPage.forwardCCFieldValues[i].text, `${this.memberData[i].name} <${this.memberData[i].email}>`);
		}
	});

	test('on select the group from @mention dropdown with zero agents', async function (assert) {
		stubCurrentAccount({temp_features: ['itsm_at_mention_group']});
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });

		await renderForwardEditor();
		setupGroupAgent.apply(this, [3, 3, { agent_count: 0 }]);

		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@' + this.groupsData[0].name.slice(0, 3));
		let option = AtMentionPage.atMentionMenuGroups[0];
		const item = this.groupsData.findBy('id', AtMentionPage.atMentionMenuGroups[0].id);

		assert.equal(AtMentionPage.atMentionMenuGroups[0].text, item.name);
		assert.equal(AtMentionPage.atMentionMenuGroups[0].email, this.intl.t('fs.common.at_mention_members', {
			count: 0
		}), 'option should have 0 agents');
		await option.selectUser();

		triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		assert.equal(AtMentionPage.mentionedGroupInEditor.length, 0, 'at-mentioned group should not be added in editor');
		assert.equal(AtMentionPage.forwardCCFieldValues.length, 0, 'cc field should not have any group');
	});

	test('on select the group from @mention dropdown with zero agents using keyboard', async function (assert) {
		stubCurrentAccount({temp_features: ['itsm_at_mention_group']});
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });

		await renderForwardEditor();
		setupGroupAgent.apply(this, [3, 3, { agent_count: 0 }]);

		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@' + this.groupsData[0].name.slice(0, 3));
		let optionId = AtMentionPage.atMentionMenuGroups[0].id;

		const item = this.groupsData.findBy('id', AtMentionPage.atMentionMenuGroups[0].id);
		const listItems = document.querySelectorAll('li');

		// Loop through the <li> elements
		for (let index = 0; index < listItems.length; index ++) {
				if (listItems[index].querySelector(`[data-at-mentioned-group-id="${optionId}"]`)) {
						break;
				}
				triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keydown', 'ArrowDown');
				triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'ArrowDown');
		}
		assert.equal(AtMentionPage.atMentionMenuGroups[0].text, item.name);
		assert.equal(AtMentionPage.atMentionMenuGroups[0].email, this.intl.t('fs.common.at_mention_members', {
			count: 0
		}), 'option should have 0 agents');

		triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keydown', 'Enter');
		triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		assert.equal(AtMentionPage.mentionedGroupInEditor.length, 0, 'at-mentioned group should not be added in editor');
		assert.equal(AtMentionPage.forwardCCFieldValues.length, 0, 'cc field should not have any group');
	});

	test('on select the group from @mention dropdown, at-mentioned group should be added in the editor and then on clear it should be removed', async function(assert) {
		stubCurrentAccount({temp_features: ['agent_ticket_sharing', 'itsm_at_mention_group']});
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderForwardEditor();
		setupGroupAgent.apply(this);

		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@Su');
		let option = AtMentionPage.atMentionMenuUsers[0];
		await option.selectUser();
		await triggerEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup');
		await AtMentionPage.removeAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT);
		await triggerEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup');

		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 0, 'at-mentioned user should removed in editor');
		assert.equal(AtMentionPage.forwardCCFieldValues.length, 0, 'no at-mentioned user should preset in cc fields');
	});

	test('show saved emails in cc', async function(assert) {
		stubCurrentAccount({temp_features: ['agent_ticket_sharing', 'itsm_at_mention_group']});
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		const mockTicket = await this.store.findRecord('ticket', 375);
    this.set('model', mockTicket);
		this.sinon.stub(mockTicket, 'forwardTemplate').resolves({
			forward_template: {
				quoted_text: ''
			}
		})
		this.set('savedForwardCc', ['dummy@yop.com', 'dummy2@yop.com']);
		await renderForwardEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		assert.equal(AtMentionPage.forwardCCFieldValues.length, 2, '2 emails should preset in to fields');
		this.sinon.restore();
	});

	test('error should be thrown when max limit reached for cc field', async function(assert) {
		stubCurrentAccount({temp_features: ['agent_ticket_sharing', 'itsm_at_mention_group']});
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		const mockTicket = await this.store.findRecord('ticket', 375);
		this.set('model', mockTicket);
		this.sinon.stub(mockTicket, 'forwardTemplate').resolves({
			forward_template: {
				quoted_text: ''
			}
		})
		const options = Array.from({ length: 50 }, (_, i) => `Option${i + 1}@abc.com`);
		this.set('savedForwardCc',  options);
		await renderForwardEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		assert.ok(Conversation.editorFields.limitReachedAlert, 'cc limit exceeded alert been shown');
		this.sinon.restore();
	});

	test('error should be thrown when max limit reached for bcc field', async function(assert) {
		stubCurrentAccount({temp_features: ['agent_ticket_sharing', 'itsm_at_mention_group']});
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		const mockTicket = await this.store.findRecord('ticket', 375);
		this.set('model', mockTicket);
		this.sinon.stub(mockTicket, 'forwardTemplate').resolves({
			forward_template: {
				quoted_text: ''
			}
		})
		const options = Array.from({ length: 50 }, (_, i) => `Option${i + 1}@abc.com`);
		this.set('savedForwardBcc',  options);
		await renderForwardEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		assert.ok(Conversation.editorFields.limitReachedAlert, 'bcc limit exceeded alert been shown');
		this.sinon.restore();
	});

	test('0 agents not to be added in cc', async function(assert) {
		stubCurrentAccount({temp_features: ['agent_ticket_sharing', 'itsm_at_mention_group']});
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderForwardEditor();
		setupGroupAgent.apply(this);
		const group0 = this.server.create('group', 1, 'agent_count', {agent_count: 0});
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@' + group0.name.slice(0, 3));

		let option = AtMentionPage.atMentionMenuGroups[0];
		await option.keydownSelectUser();

		await triggerEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup');
		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 0, 'at-mentioned user should removed in editor');
		assert.equal(AtMentionPage.forwardCCFieldValues.length, 0, 'no at-mentioned user should preset in cc fields');
	});

	test('Count should be based on is agentDeleted', async function(assert) {
		stubCurrentAccount({temp_features: ['agent_ticket_sharing', 'itsm_at_mention_group']});
		stubCurrentUser({ preferences: { shortcuts_enabled: false } });
		await renderForwardEditor();
		const group = this.server.createList('group', 3, 'agent_count', {
			agent_count: 3,
			deleted_agents: 2,
		});
		setupGroupAgent.apply(this);
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@' + group[0].name.slice(0, 3));
		await triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		const option = AtMentionPage.atMentionMenuGroups[0];
		assert.equal(option.email, this.intl.t('fs.common.at_mention_members', {
			count: 1
		}));
	});

	test('@mentiion removing group should not remove users if they are added specifically', async function (assert) {
		stubCurrentAccount({ preferences: { shortcuts_enabled: false }, temp_features: ['itsm_at_mention_group'] });
		await renderForwardEditor();
		setupGroupAgent.apply(this);
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);
		const editor = document.querySelector(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT)
		let text;

		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@' + this.memberData[0].name.slice(0, 3));
		await triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		let option = AtMentionPage.atMentionMenuUsers[0];
		let memberItem = this.memberData.findBy('id', option.id);
		assert.equal(option.text, memberItem.name);
		await option.selectUser();
		assert.equal(AtMentionPage.mentionedUsersInEditor.length, 1, 'at-mentioned user should added in editor');

		const oneGroupAndMember = [this.memberData[0], {...this.groupsData[0], isGroup: true, agentCount: this.groupsData[0].agent_count}];
		text = oneGroupAndMember.map(item => selectTemplate(item)).join(' ');
		await fillIn(editor, text);
		await triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');

		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, {
			...this.groupsData[0],
			isGroup: true,
			agentCount: this.groupsData[0].agent_count,
			showLoader: true
		});

		await waitUntil(function() {
			return find('.conversation-mention-item-spinner') === null
		}, { timeout: 3000 });

		assert.equal(AtMentionPage.forwardCCFieldValues.length, this.groupsData[0].agent_count, 'at-mentioned user should added in editor');

		await AtMentionPage.removeAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT);

		await triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		assert.equal(AtMentionPage.forwardCCFieldValues.length, 1);
		await fillIn(editor, '');
		await triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		await waitUntil(function() {
			return AtMentionPage.forwardCCFieldValues.length === 0
		}, { timeout: 3000 });
		assert.equal(AtMentionPage.forwardCCFieldValues.length, 0);

		const multipleGroupAndMember = [
			this.memberData[0],
			{...this.groupsData[0], showLoader: true, isGroup: true, agentCount: this.groupsData[0].agent_count},
			{...this.groupsData[1], showLoader: true, isGroup: true, agentCount: this.groupsData[1].agent_count}
		];
		text = multipleGroupAndMember.map(item => selectTemplate(item)).join(' ')
		await fillIn(editor, text);

		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, this.memberData[0]);
		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, {...this.groupsData[0], isGroup: true, agentCount: this.groupsData[0].agent_count, showLoader: true});
		await waitUntil(() => {
			return find('.conversation-mention-item-spinner') === null
		}, { timeout: 3000 });
		await AtMentionPage.dispatchAtMentionAdded(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, {...this.groupsData[1], isGroup: true, agentCount: this.groupsData[1].agent_count, showLoader: true});

		await triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		await waitUntil(function() {
			return find('.conversation-mention-item-spinner') === null
		}, { timeout: 3000 });

		let maxMembers = Math.max(...multipleGroupAndMember.map(i => i.agentCount || 0));

		assert.equal(AtMentionPage.forwardCCFieldValues.length, maxMembers);
		// Removing 1 / 2 group
		await AtMentionPage.removeAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT);
		await triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');
		maxMembers = Math.max(...multipleGroupAndMember.slice(0, -1).map(i => i.agentCount || 0))
		assert.equal(AtMentionPage.forwardCCFieldValues.length, maxMembers);

		// Removing 2 / 2 group
		await AtMentionPage.removeAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT);
		await triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');

		assert.equal(AtMentionPage.forwardCCFieldValues.length, 1);
	});

	test('@mentiion sorting group', async function (assert) {
		stubCurrentAccount({ preferences: { shortcuts_enabled: false }, temp_features: ['itsm_at_mention_group'] });
		await renderForwardEditor();
		await waitFor(SELECTORS.EDITIOR_WARPPER_CONTAINER);

		const groups = [
			this.server.create('group', 'agent_count', { agent_count: 3 }),
			this.server.create('group', 'agent_count', { agent_count: 0 }),
			this.server.create('group', 'agent_count', { agent_count: 0 }),
			this.server.create('group', 'agent_count', { agent_count: 1 }),
			this.server.create('group', 'agent_count', { agent_count: 2 }),
		];

		setupGroupAgent.apply(this, [3, 0]);

		await AtMentionPage.triggerAtMention(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, '@' + groups[0].name.slice(0, 3));
		await triggerKeyEvent(SELECTORS.FORWARD.FROALA_EDITIOR_FR_ELEMENT, 'keyup', 'Enter');

		assert.equal(AtMentionPage.atMentionMenuGroups[0].email, this.intl.t('fs.common.at_mention_members', {
			count: 3
		}))
		assert.equal(AtMentionPage.atMentionMenuGroups[1].email, this.intl.t('fs.common.at_mention_members', {
			count: 1
		}))
		assert.equal(AtMentionPage.atMentionMenuGroups[2].email, this.intl.t('fs.common.at_mention_members', {
			count: 2
		}))
		assert.equal(AtMentionPage.atMentionMenuGroups[3].email, this.intl.t('fs.common.at_mention_members', {
			count: 0
		}))
		assert.equal(AtMentionPage.atMentionMenuGroups[4].email, this.intl.t('fs.common.at_mention_members', {
			count: 0
		}))
	});

  test('should list SR attachments in the forward editor', async function (assert) {

    this.server.get('/api/_/tickets/:id/forward-template', async () => {
      const forwardTemplate = this.server.create('forward-template');
      return {
      forward_template: forwardTemplate
    };
  });
  await renderForwardEditor();
  assert.ok(Conversation.hasSRAttachment, 'SR Attachment file is shown in the forward editor');
  });

	module('Solutions Quick Preview', function() {
		test('should enable solutions quick preview when mee_solutions_preview temp feature is enabled', async function(assert) {
			stubCurrentAccount({
				temp_features: ['mee_solutions_preview']
			});

			await renderForwardEditor();

			// Open solutions modal
			await Conversation.editorFields.addSolutionArticle();

			// Wait for modal to appear
			await waitFor('[data-test-id="insert-solution-modal"]');

			assert.ok(SolutionsModalPage.modal.hasQuickPreviewClass, 'Modal should have quick-preview-modal class when temp feature is enabled');
		});

		test('should disable solutions quick preview when mee_solutions_preview temp feature is not enabled', async function(assert) {
			stubCurrentAccount({
				temp_features: []
			});

			await renderForwardEditor();

			// Open solutions modal
			await Conversation.editorFields.addSolutionArticle();

			// Wait for modal to appear
			await waitFor('[data-test-id="insert-solution-modal"]');

			assert.notOk(SolutionsModalPage.modal.hasQuickPreviewClass, 'Modal should not have quick-preview-modal class when temp feature is not enabled');
		});
	});
});

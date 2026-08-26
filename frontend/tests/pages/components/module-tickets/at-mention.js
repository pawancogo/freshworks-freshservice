import { settled, triggerEvent, typeIn, triggerKeyEvent, fillIn } from '@ember/test-helpers';
import { clickable, focusable, create, isVisible, text, attribute, collection, triggerable } from 'ember-cli-page-object';
import { A } from '@ember/array';
import { getContext } from '@ember/test-helpers';

export const SELECTORS = {
	AT_MENTION_MENU_CONTAINER: '.at-mention-container',
	EDITIOR_WARPPER_CONTAINER: '.froala-editor-container',
	AT_MENTION_TEST_CONTINER: 'body',
	AT_MENTION_HIGHLIGHTED_OPTION: 'ul li.highlight',
	MENTIONED_IN_EDITIOR: '.at-mentioned-user',
	MENTIONED_GROUP_IN_EDITIOR: '.at-mentioned-group',
	atMentionNoMatch: '[data-test-id="at-mention-no-match"]',
	FORWARD: {
		FROALA_EDITIOR_FR_ELEMENT: '[data-test-id="forward-editor"]  .fr-element',
		CC_FIELD: '[data-test-field-name="cc-field"] .ember-power-select-multiple-options .ember-power-select-multiple-option',
	},
	REPLY: {
		FROALA_EDITIOR_FR_ELEMENT: '[data-test-id="reply-editor"]  .fr-element',
		CC_FIELD: '[data-test-field-name="cc-field"] .ember-power-select-multiple-options .ember-power-select-multiple-option',
	},
	NOTE: {
		FROALA_EDITIOR_FR_ELEMENT: '[data-test-id="note-editor"]  .fr-element',
		TO_FIELD: '[data-test-field-name="to-field"] .ember-power-select-multiple-options .ember-power-select-multiple-option',
	}
}

const placeCaretAtEnd = function(el) {
  el.focus();
  if (typeof window.getSelection != 'undefined'
          && typeof document.createRange != 'undefined') {
    let range = document.createRange();
    range.selectNodeContents(el);
    range.collapse(false);
    let sel = window.getSelection();
    sel.removeAllRanges();
    sel.addRange(range);
  } else if (typeof document.body.createTextRange != 'undefined') {
    let textRange = document.body.createTextRange();
    textRange.moveToElementText(el);
    textRange.collapse(false);
    textRange.select();
  }
}

export default create({
	isDropdownVisible: isVisible(SELECTORS.AT_MENTION_MENU_CONTAINER, { testContainer: SELECTORS.AT_MENTION_TEST_CONTINER }),
	selectUser: clickable(SELECTORS.AT_MENTION_HIGHLIGHTED_OPTION, { testContainer: SELECTORS.AT_MENTION_TEST_CONTINER }),
	atMentionMenuUsers: collection('.at-mention-container ul li .at-mention-item-user-wrapper', {
		selectUser: clickable(''),
		keydownSelectUser: triggerable('keydown', '', { eventProperties: { keyCode: 13 } }),
		text: text('.at-name'),
		id: attribute('data-tribute-menu-item-id', ''),
		email: text('.at-email'),
		testContainer: SELECTORS.AT_MENTION_TEST_CONTINER
	}),
	atMentionMenuGroups: collection('.at-mention-container ul li .at-mention-item-group-wrapper', {
		keydownSelectUser: triggerable('keydown', '', { eventProperties: { keyCode: 13 } }),
		selectUser: clickable(''),
		text: text('.at-name'),
		id: attribute('data-tribute-menu-item-id', ''),
		email: text('.at-email'),
		testContainer: SELECTORS.AT_MENTION_TEST_CONTINER
	}),
	atMentionMenuFocus: focusable(SELECTORS.AT_MENTION_MENU_CONTAINER,  { testContainer: SELECTORS.AT_MENTION_TEST_CONTINER }),
	atMentionMenuNoMatchVisible: isVisible(SELECTORS.atMentionNoMatch, { testContainer: SELECTORS.AT_MENTION_TEST_CONTINER }),
	mentionedUsersInEditor: collection(SELECTORS.MENTIONED_IN_EDITIOR,  {
		taggedValue: text(''),
		userIdDataAttribute: attribute('data-at-mentioned-user-id', ''),
		userEmailDataAttribute: attribute('data-at-mentioned-user-email')
	}),
	mentionedGroupInEditor: collection(SELECTORS.MENTIONED_GROUP_IN_EDITIOR,  {
		taggedValue: text(''),
		groupIdDataAttribute: attribute('data-at-mentioned-group-id', ''),
		groupNameDataAttribute: attribute('data-at-mentioned-group-name')
	}),

	noteToFieldValues: collection(SELECTORS.NOTE.TO_FIELD, {
		text: text('')
	}),

	forwardCCFieldValues: collection(SELECTORS.FORWARD.CC_FIELD, {
		text: text('')
	}),

	replyCCFieldValues: collection(SELECTORS.REPLY.CC_FIELD, {
		text: text('')
	}),

	async triggerAtMention(editorSelector, inputText){
		let editor = document.querySelector(editorSelector);
		await triggerEvent(editor, 'keydown');
		await typeIn(editorSelector, inputText);
		placeCaretAtEnd(editor);
		await triggerEvent(editor, 'keyup');
	},

	// Fast version using fillIn instead of typeIn for tests with long text
	async triggerAtMentionFast(editorSelector, inputText){
		let editor = document.querySelector(editorSelector);
		await triggerEvent(editor, 'keydown');
		await fillIn(editorSelector, inputText);
		placeCaretAtEnd(editor);
		await triggerEvent(editor, 'keyup');
	},

	async dispatchAtMentionAdded(editorSelector, eventObj) {
		let editor = document.querySelector(editorSelector);
		await triggerEvent(editor, 'tribute-replaced', { detail: { item: { original: eventObj } }});
	},

	async removeAtMention(editorSelector) {
		let editor = document.querySelector(editorSelector);
		placeCaretAtEnd(editor);
    await triggerKeyEvent(editor, 'keydown', 'Backspace'); // remove first space after at-mention element
    await triggerKeyEvent(editor, 'keydown', 'Backspace'); // delete at-mention user
	}
});


export async function setupGroupAgent(agentCount = 3, groupCount = 3, groupOption = {}) {
	this.agentsGroups = this.owner.lookup('service:agents-groups');
	const context = getContext();
	this.server.createList('agent', agentCount ?? 3, 'details');
	this.server.createList('group', groupCount ?? 3, 'agent_count', groupOption);
	this.memberData = A(context.server.db.agents);
	this.groupsData = A(context.server.db.groups);
	await settled()
	this.agentsGroups.mappedAgentGroups = this.groupsData.reduce((acc, item) => {
		acc.set(item.id,
			this.memberData.slice(0, item.agent_count).map(i => ({
				...i,
				value: i.name,
				details: `${i.name} <${i.email}>`,
			}))
		);
		return acc;
	}, new Map());
}

export const selectTemplate = (item) => {
	if (item.isGroup) {
		return `<span
				class="at-mentioned-group fr-deletable"
				contenteditable="false"
				data-at-mentioned-group-id="${item.id}"
				data-at-mentioned-group-name="${item.name}"
			>
				@${item.name}
			</span>`;
	} else {
		return `<a
				class="at-mentioned-user fr-deletable"
				contenteditable="false"
				data-at-mentioned-user-id="${item.id}"
				data-at-mentioned-user-email="${item.email}"
				href="mailto:${item.email}"
				>
				@${item.name}
			</a>`;
	}
}

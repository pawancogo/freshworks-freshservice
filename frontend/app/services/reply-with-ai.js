import Service from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { run } from '@ember/runloop';

//this sample text is used for additional visibility check for the {{in-element}} element inside which reply-using-ai component is wrapped
const DEFAULT_RESP_CONTENT = 'set generated text';

export default class ReplyWithAiService extends Service {
	@tracked respcontent = null;
	@tracked _elementRef = null;

	addGhostReply(editorInstance, elementId = 'reply-using-ai') {
		let replyUsingAiEle = document.getElementById(elementId);

		if (!replyUsingAiEle) {
			this._editorInstance = editorInstance;
			editorInstance.editor.html.insert(
				`<div data-test-id="${elementId}" id="${elementId}" contenteditable="false"></div>`,
				false
			);
			this.respcontent = DEFAULT_RESP_CONTENT;

			const froalaEditableDiv = editorInstance.editor.el;
			this._setupOutsideClickHandler(froalaEditableDiv);

			this._elementRef = document.getElementById(elementId);
		} else {
			this._elementRef = replyUsingAiEle;
		}
	}

	_setupOutsideClickHandler() {
		this._outsideClickHandler = (event) => {
			const isElementRef = this._elementRef?.contains(event.target);

			if (!isElementRef) {
				run(() => this.removeGhostReply());
			}
		};

		document.addEventListener('mousedown', this._outsideClickHandler);
	}

	removeGhostReply(elementId = 'reply-using-ai') {
		let replyUsingAiEle = document.getElementById(elementId);

		if (!replyUsingAiEle) return;

		this.respcontent = null;

		const btn = replyUsingAiEle.querySelector('.reply-using-ai-button');
		if (btn) btn.remove();

		const contentFragment = document.createDocumentFragment();
		contentFragment.append(...Array.from(replyUsingAiEle.childNodes));
		replyUsingAiEle.parentNode.insertBefore(contentFragment, replyUsingAiEle);

		const fragment = document.createDocumentFragment();
		fragment.appendChild(document.createElement('br'));
		replyUsingAiEle.replaceWith(fragment);
		this._elementRef = null;
	}

	doesReplyWithAiExist(elementId = 'reply-using-ai') {
		return !!document.getElementById(elementId);
	}

	sanitizeFroalaBody(html, elementId = 'reply-using-ai') {
		let parser = new DOMParser();
		let doc = parser.parseFromString(html, 'text/html');

		let target = doc.querySelector(`#${elementId}`);
		if (target) target.remove();

		let cleanedHtml = doc.body.innerHTML;
		return cleanedHtml;
	}

	createEditorEvents(restrictedToolbarOptions = []) {
		return {
			keypress: () => {
				run(() => this.removeGhostReply());
			},
			'paste.before': () => {
				run(() => this.removeGhostReply());
			},
			contentChanged: () => {
				run(() => this.removeGhostReply());
			},
			'commands.after': (cmd) => {
				if (restrictedToolbarOptions.includes(cmd)) {
					run(() => this.removeGhostReply());
				}
			},
		};
	}

	triggerDropdownState(state) {
		const customEvent = new CustomEvent('setReplyUsingAiDropdownState', {
			detail: { state },
		});
		document.dispatchEvent(customEvent);
	}
}

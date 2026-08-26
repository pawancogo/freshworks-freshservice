import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { REACT_COMPONENTS_MAP, LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';
import { MESSAGE_ACTIONS } from 'freshservice/constants/tinymce-editor/message-actions';

/**
 * TinyMCE Editor Extended — Ember wrapper around the React MFE TinyMCE editor.
 *
 * Handles:
 * - Rendering the React MFE via RenderReactComponent
 * - Building an editorModifier adapter so the existing WritingAssistant
 *   Ember component works without modification.
 * - Message-channel communication (lifecycle + data) with the React MFE
 *
 * @arg {Object}   config          — TinyMCE editor config; optional `contentCss` (`string[]`) appended after `getTinyMceContentCss()`
 * @arg {string}   content         — Initial editor HTML; live updates go through @onContentChange (uncontrolled)
 * @arg {Function} onContentChange — Called when editor content changes
 * @arg {boolean}  disabled        — Disable the editor
 * @arg {string}   name            — Input name attribute
 * @arg {Object}   model           — Model object passed to editor
 * @arg {Object}   language        — Language hash (e.g. { code: 'en' })
 * @arg {Function} onEditorReady   — Optional callback when editor is mounted; receives an API object
 *                                   with { updateContent(html) } for programmatic content updates
 */
export default class TinymceEditorExtendedComponent extends Component {
	@service currentUser;
	@service currentAccount;
	@service intl;

	@tracked editorMessagePort = null;
	@tracked writingAssistantPortalElement = null;
	@tracked editorInstance = null;
	@tracked editorBookmark = null;
	activeEditorNotification = null;

	get reactComponentMap() {
		return REACT_COMPONENTS_MAP.richTextEditorTinyMce;
	}

	get disabled() {
		return this.args.disabled;
	}

	get editorProps() {
		const { events = {}, ...config } = this.mergedEditorConfig;
		return {
			config,
			hosting: this.currentAccount.tinyMceHostingMode,
			initialValue: this.args.content,
			onEditorChange: this.args.onContentChange,
			disabled: this.args.disabled,
			name: this.args.name ?? 'description',
			onInit: this.onEditorInit,
			...events,
		};
	}

	/**
	 * Caller `@config` merged with a TinyMCE base layer: `contentCss` is always `[...getTinyMceContentCss(), ...page]`
	 * where optional `page` is `@config.contentCss` as a `string[]`.
	 * Optional `events` stays on this object for callers; `editorProps` peels it off so `config` is pure TinyMCE init.
	 * Drops the writing-assistant placeholder from `customToolbarItems` when the account does not have Writing Assistant.
	 */
	get mergedEditorConfig() {
		const userConfig = this.args.config ?? {};
		const pageUrls = userConfig.contentCss ?? [];
		const tinyMceBaseConfig = {
			contentCss: [...this.currentAccount.getTinyMceContentCss(), ...pageUrls],
		};
		const mergedConfig = { ...userConfig, ...tinyMceBaseConfig };
		const customOptions = mergedConfig.customToolbarItems;
		if (!customOptions?.length) {
			return mergedConfig;
		}
		const waEnabled = this.currentUser.hasWritingAssistantEnabled();
		const customToolbarItems = customOptions.filter((item) => {
			if (item?.name === 'writing-assistant' && item?.type === 'placeholder') {
				return waEnabled;
			}
			return true;
		});
		return { ...mergedConfig, customToolbarItems };
	}

	get disableWritingAssistSelect() {
		const fallback = this.args.content || '';
		if (!this.editorInstance) {
			return !fallback.trim();
		}
		const content = this.editorInstance.getContent({ format: 'text' }) || fallback;
		return !content.trim();
	}

	get customToolbarItemsNames() {
		return (
			this.mergedEditorConfig?.customToolbarItems
				?.map((item) => item?.name)
				.filter(Boolean) ?? []
		);
	}

	get canShowWritingAssistant() {
		return Boolean(
			this.currentUser.hasWritingAssistantEnabled() &&
				this.customToolbarItemsNames.includes('writing-assistant') &&
				this.writingAssistantPortalElement &&
				!this.disabled
		);
	}

	/**
	 * Adapter for rich-text consumers (Writing Assistant, etc.).
	 */
	get editorModifier() {
		return {
			getSelectedContent: () => this.getSelectedContent(),
			captureEditorBookmark: () => this.stashEditorBookmark(),
			replaceSelectedContent: (html) => this.replaceSelectedContent(html),
			disableEditor: () => this.disableEditor(),
			enableEditor: () => this.enableEditor(),
		};
	}

	@action
	getSelectedContent() {
		const editor = this.editorInstance;
		if (!editor) {
			this.editorBookmark = null;
			return this.args.content || '';
		}
		// isCollapsed: true when caret only or no selection; false when there is a highlighted range
		// When there is a highlighted range, return the selected content and stash the bookmark
		if (editor.selection?.isCollapsed() === false) {
			const selected = editor.selection?.getContent({ format: 'text' }) ?? '';
			if (selected.trim()) {
				this.stashEditorBookmark();
				return selected;
			}
		}
		this.editorBookmark = null;
		return editor.getContent({ format: 'text' }) ?? '';
	}

	/**
	 * TinyMCE selection bookmark, stashed before async work (e.g. Writing Assistant)
	 * sent on the next replace message as payload.bookmark.
	 */
	@action
	stashEditorBookmark() {
		if (!this.editorInstance) {
			this.editorBookmark = null;
			return;
		}
		// getBookmark serializes the selection; TinyMCE can throw if the iframe/selection is not ready.
		// Clear stash on failure so calling functions are not interrupted.
		try {
			this.editorBookmark = this.editorInstance.selection?.getBookmark(2, true) ?? null;
		} catch {
			this.editorBookmark = null;
		}
	}

	@action
	replaceSelectedContent(html) {
		const stashedBookmark = this.editorBookmark;
		this.editorBookmark = null;

		if (!this.editorInstance) return;

		// Stash alone: after async external action, caret may be collapsed with empty getContent() but bookmark restores insert point.
		const hasSelectedContent =
			stashedBookmark != null || !!this.editorInstance.selection?.getContent();

		if (hasSelectedContent) {
			const payload = stashedBookmark != null ? { bookmark: stashedBookmark } : {};
			this.applySelectedContentUpdate(html, payload);
		} else {
			this.applyFullContentUpdate(html, { bookmark: 'end' });
		}
	}

	@action
	disableEditor() {
		this.setEditorDisabledState(true);
	}

	@action
	enableEditor() {
		this.setEditorDisabledState(false);
	}

	/**
	 * @param {string} action — one of MESSAGE_ACTIONS values
	 * @param {Object} [payload] — message payload
	 */
	@action
	postMessage(action, payload) {
		const message =
			payload !== undefined ? { action, payload } : { action };
		this.editorMessagePort?.postMessage(message);
	}

	/**
	 * Document HTML replace as one TinyMCE undo step.
	 * @param {object} editor — TinyMCE editor instance
	 * @param {string} html
	 */
	setContentWithUndoTransaction(editor, html) {
		editor.undoManager.transact(() => {
			editor.setContent(html);
		});
	}

	/**
	 * Full document replace (e.g. Freddy)`
	 * handler — runs on `editorInstance`.
	 * @param {string} html
	 * @param {Object} [extraPayload]
	 * @param {string} [extraPayload.bookmark] — `'end'` places caret at document end after set
	 */
	@action
	applyFullContentUpdate(html, extraPayload = {}) {
		const newContent = html ?? '';
		if (!this.editorInstance) {
			return;
		}
		const editor = this.editorInstance;
		if (editor.getContent() === newContent) return;
		this.setContentWithUndoTransaction(editor, newContent);
		const finalContent = editor.getContent();
		this.args.onContentChange?.(finalContent);
		const bookmark = extraPayload?.bookmark;
		if (bookmark === 'end' || bookmark == null) {
			this.placeSelectionAtDocumentEnd(editor);
		}
	}

	/**
	 * Selection-scoped replace (e.g. Writing Assistant).
	 * @param {string} html
	 * @param {Object} [extraPayload]
	 * @param {object} [extraPayload.bookmark] — TinyMCE bookmark from `stashEditorBookmark`
	 */
	@action
	applySelectedContentUpdate(html, extraPayload = {}) {
		const replacement = html ?? '';
		if (!this.editorInstance) {
			return;
		}
		const editor = this.editorInstance;
		const bookmark = extraPayload?.bookmark;
		if (bookmark) {
			editor.selection.moveToBookmark(bookmark);
		}
		// After restore, selection may still be collapsed with empty getContent(); bookmark alone
		// defines the insert point (see replaceSelectedContent comment).
		if (editor.selection.getContent()) {
			editor.selection.setContent(replacement);
		} else {
			this.setContentWithUndoTransaction(editor, replacement);
			this.placeSelectionAtDocumentEnd(editor);
		}
		const finalContent = editor.getContent();
		this.args.onContentChange?.(finalContent);
	}

	/**
	 * Caret at end of document after full replace
	 */
	placeSelectionAtDocumentEnd(editor) {
		try {
			editor.focus();
			const body = editor.getBody();
			if (!body) return;
			editor.selection.select(body, true);
			editor.selection.collapse(false);
		} catch {
			/* iframe / body not ready */
		}
	}

	@action
	setEditorDisabledState(isDisabled) {
		this.postMessage(
			isDisabled
				? MESSAGE_ACTIONS.disableEditor
				: MESSAGE_ACTIONS.enableEditor,
		);
	}

	@action
	onEditorInit(_event, editor) {
		this.editorInstance = editor;
		this.args.onEditorReady?.({ updateContent: (html) => this.updateContent(html) });
	}

	/**
	 * Opens a TinyMCE banner on this editor’s `notificationManager`.
	 * ({@link https://www.tiny.cloud/docs/tinymce/latest/creating-custom-notifications/})
	 *
	 * @param {{ text: string, type?: string, timeout?: number, stripIcon?: boolean, stripDismiss?: boolean }} options
	 * @returns {{ close: () => void, getEl?: () => HTMLElement } | null}
	 */
	openEditorNotification(options) {
		const editor = this.editorInstance;
		const notificationManager = editor?.notificationManager;
		if (!notificationManager) {
			return null;
		}
		this.closeActiveEditorNotification();
		const {
			text,
			type = 'info',
			timeout = 0,
			stripIcon = false,
			stripDismiss = false
		} = options;
		const notification = notificationManager.open({ text, type, timeout });
		if (stripIcon || stripDismiss) {
			this.stripTinyMceNotificationIconAndDismiss(notification, options);
		}
		this.activeEditorNotification = notification;
		return notification;
	}

	/** Closes the notification opened via `openEditorNotification` (single slot). */
	closeActiveEditorNotification() {
		this.activeEditorNotification?.close?.();
		this.activeEditorNotification = null;
	}

	/**
	 * Theme notification UI always includes `.tox-notification__icon` and
	 * `.tox-notification__dismiss`; there is no init flag to omit them.
	 */
	stripTinyMceNotificationIconAndDismiss(notification, options) {
		const root = notification?.getEl?.();
		if (!(root instanceof HTMLElement)) {
			return;
		}
		options.stripDismiss && root.querySelector('.tox-notification__dismiss')?.remove();
		options.stripIcon && root.querySelector('.tox-notification__icon')?.remove();
	}

	/**
	 * Writing Assistant refine: show / hide progress via `openEditorNotification`.
	 * @param {boolean} inProgress
	 * @param {{ loadingText?: string }} [meta]
	 */
	@action
	onRefineTextProgressNotification(inProgress, meta = {}) {
		if (inProgress) {
			const text = meta.loadingText ?? '';
			this.openEditorNotification({
				text,
				type: 'info',
				timeout: 0,
				stripIcon: true,
				stripDismiss: true
			});
		} else {
			this.closeActiveEditorNotification();
		}
	}

	/**
	 * Called by the parent component to update the editor content(Example: Freddy article generation).
	 * @param {string} html - The HTML content to update the editor with.
	 */
	@action
	updateContent(html) {
		this.applyFullContentUpdate(html, { bookmark: 'end' });
	}

	/**
	 * Keeps the tinymce editor disabled state in sync with @disabled (message channel).
	 * onLifecycleEvent calls this once the port exists.
	 */
	@action
	syncDisabledStateInEditor() {
		this.setEditorDisabledState(this.disabled);
	}

	@action
	onLifecycleEvent(message, messagePort) {
		if (message?.action === LIFECYCLE_EVENTS.componentMounted) {
			this.editorMessagePort = messagePort;
			this.syncDisabledStateInEditor();
		}
	}

	@action
	onMessage(messageData) {
		const payload = messageData?.payload;
		switch (messageData?.action) {
			case 'tinyMCECustomToolbarPlaceholderReady':
				if (payload?.name === 'writing-assistant') {
					const btn = document.querySelector(
						'[data-mce-name="writing-assistant"]'
					);
					this.writingAssistantPortalElement = btn?.closest('.tox-toolbar__group') ?? null;
				}
				break;
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.closeActiveEditorNotification();
		this.writingAssistantPortalElement = null;
		this.editorMessagePort = null;
		this.editorInstance = null;
		this.editorBookmark = null;
	}
}

import { FROALA_TOOLBAR_OPTIONS_ALL } from 'freshservice/constants/froala-editor/all';

// Config specific to solution article form
const FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM = {
	fieldOptions: {
		...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions,
		...{
			placeholderText: 'fs.form.froala.textarea_placeholder',
			height: 600,
			keepFormatOnDelete: true,
			toolbarButtons: [...FROALA_TOOLBAR_OPTIONS_ALL.fieldOptions.toolbarButtons, 'freddyAi', 'writing-assistant'],
			events: {
				blur: function () {
					document.getElementsByClassName('page-content')[0].classList.remove('focus');
				},
				focus: function () {
					document.getElementsByClassName('page-content')[0].classList.add('focus');
				},
				keydown: function (e) {
					const editor = this;
					// when deleting content inside table cell using selection and then pressing backspace or delete, 
					// add <br> at the end of the td if cell content is empty
					if ((e.key === 'Backspace' || e.key === 'Delete')) {
						const selection = editor.selection.element();
						const td = selection.closest('td');
						// Only run the <br> logic if the cell is empty
						if (td && !td?.textContent?.trim()) {
							const htmlContent = td.innerHTML.trim();
							if (!htmlContent.endsWith('<br>')) {
								td.innerHTML += '<br>';
							}
						}
					}
				},
				'commands.after': function (cmd, val) {
					if (cmd === 'linkEdit') {
						const popup = document.querySelector('.fr-popup.fr-active'); // popup --> linkEditPopup
						const popupRect = popup.getBoundingClientRect();
						const editableArea = document.querySelector('[data-test-field-name="description"] .fr-element');
						const editableAreaRect = editableArea.getBoundingClientRect();
						const docDirection = getComputedStyle(document.body).direction;

						if (docDirection === 'ltr' && (popupRect.left < editableAreaRect.left)) {
							const popupLeft = editableAreaRect.left - popup.offsetParent.getBoundingClientRect().left;
							popup.style.left = `${popupLeft}px`;
						} else if (docDirection === 'rtl' && (popupRect.right > editableAreaRect.right)) {
							const popupLeft = document.documentElement.clientWidth - (popup.offsetParent.getBoundingClientRect().right - editableAreaRect.right) - popupRect.width;
							popup.style.left = `${popupLeft}px`;
						}
					}

					if (cmd === 'linkInsert') {
						const element = this.selection.element();
						if (element.parentElement.tagName === 'SPAN') {
							element.parentElement.style.color = '';
						}
						const link = this.link.get();
						const href = link.href;
						if (href.startsWith('mailto:')) {
							const mailAddress = href.substring(href.indexOf(':') + 1);
							if (/^[a-zA-Z]+:/.test(mailAddress)) {
								link.href = mailAddress;
							}

						}
					}

					if (cmd === 'paragraphFormat') {
						const selectedElem = this.selection.element();
						const targetElem = selectedElem.closest(val.toLowerCase());
						const removeFontSize = (elem) => {
							elem.style.fontSize = '';
							for (const child of elem?.children) {
								removeFontSize(child);
							}
						}

						removeFontSize(targetElem ? targetElem : selectedElem);
					}
				},
				'commands.before': function (cmd) {
					if (cmd === 'linkOpen') {
						window.open(this.link.get().href, '_blank', 'noopener,noreferrer');
						return false;
					}
					if (cmd === 'linkEdit') {
						const link = this.link.get();
						link.href = decodeURIComponent(link.getAttribute('href'));
					}
				},
				'paste.after': function () {
					let childElements = this.$el[0].children;
					// this is to set the margin left 0, when its in negative value
					for (let index = 0; index < childElements.length; index++) {
						let elementStyle = childElements[index].style;
						if (elementStyle?.marginLeft?.startsWith('-')) {
							elementStyle.setProperty('margin-left', 0);
						}
						if (elementStyle?.textIndent?.startsWith('-')) {
							elementStyle.setProperty('text-indent', 0);
						}
					}
				}
			}
		}
	}
};

export {
	FROALA_TOOLBAR_OPTIONS_ARTICLE_FORM
}

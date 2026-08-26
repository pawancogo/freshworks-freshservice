import Component from '@glimmer/component';
import { run } from '@ember/runloop';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { htmlSafe } from '@ember/template';
import { inject as service } from '@ember/service';
import { RTL_LANGUAGES } from 'freshservice/constants/portal-designer';
import { unescapeAndSanitize } from 'freshservice/helpers/unescape-and-sanitize';

export default class PortalDesignerCustomTranslationsLanguageCardComponent extends Component {
    @service('portal-designer-translations') portalDesignerTranslations;
    @tracked enableFroala = false;
    @tracked translationHTML = this.args.translation;
    @tracked options = this.froalaOptions;

		get translationText(){
			return unescapeAndSanitize([this.translationHTML, { "ALLOWED_TAGS":[] }]);
		}

    get froalaOptions(){
        let options = this.portalDesignerTranslations.froalaOptions;
        options['events']['blur']=this.onFroalaBlur();
				options['onFroalaEditorIniated'] = this.onFroalaInit;
				if(RTL_LANGUAGES.includes(this.args.langCode)) options['direction'] = 'rtl';
				else options.direction='auto';
        return options;
    }

    onFroalaBlur(){
        let self = this; //need access to both editor and component context, so storing component context in "self".
        return function(){
            if(self.portalDesignerTranslations.placeholderModalStatus()){ //editor shouldn't get destoryed if modal is open
                return true;
            }
            let updatedHtml = htmlSafe(this.html.get());
            self.translationHTML = updatedHtml; //accessing "self" through closure
            self.toggleFroala();
						// Removing bound event listeners to avoid memory leaks
            this.events.$off();
						document.querySelector(`#${self.args.langCode}-lang-card .fr-element`).removeEventListener('mouseup', self.onTextEdit);
						document.querySelector(`#${self.args.langCode}-lang-card .fr-element`).removeEventListener('keydown', self.onTextEdit);
            this.destroy();
        }
    }

	isPlaceholderElement(node){
		return node.parentElement.closest('.placeholder-text[data-ce-intl-placeholder]');
	}
	isExtraSpaceNeeded(siblingNode, isPrevious){
		if(!siblingNode) return true;

		//* Sibling is not text node
		if(siblingNode.nodeType!==Node.TEXT_NODE)
			return siblingNode.innerHTML!=="&nbsp;";

		//* Sibling is a text node
		let spaceIndex = isPrevious && siblingNode.wholeText.length-1 || 0;
		return siblingNode.wholeText[spaceIndex]!==" ";
	}

	@action
	onFroalaInit(editor){

		run.next((editor)=>{
			//* Placing the caret at the end
			editor.selection.setAtEnd(editor.$el.get(0));
      editor.selection.restore();

			//* 1.Adding mouseup and keyup event listeners to manually handle placeholder selection
			//* 2.To treat placeholder element as a single character and to disable clearFormatting option alone when the selection contains placeholder element as the clearFormatting option will remove all the HTML tags within the selection
			document.querySelector(`#${this.args.langCode}-lang-card .fr-element`).addEventListener('mouseup', this.onTextEdit);
			document.querySelector(`#${this.args.langCode}-lang-card .fr-element`).addEventListener('keydown', this.onTextEdit);
		}, editor);
	}
	@action
	onTextEdit(event){

    let oldSelectionNode = window.getSelection().anchorNode;
		run.next(()=>{
			let selection = window.getSelection();
			let anchorNode = selection.anchorNode; //* Node at selection start
			let focusNode = selection.focusNode; //* Node at selection end
			let anchorOffset = selection.anchorOffset;
			let focusOffset = selection.focusOffset;
			let backward = false;
			let position = anchorNode.compareDocumentPosition(focusNode);
			let selectionContainsPlaceholder = false;
			let RIGHT_ARROW_KEY = 39;

      if(this.isPlaceholderElement(anchorNode)){
        let anchorPlacholderNode =  anchorNode.parentElement.closest(".placeholder-text[data-ce-intl-placeholder]")
        let anchorPreviousSibling = anchorPlacholderNode.previousSibling;
        if(this.isExtraSpaceNeeded(anchorPreviousSibling, true)){
          anchorPlacholderNode.insertAdjacentHTML('beforebegin', `<span class="extra-space">&nbsp;</span>`);
        }
      }

      if(this.isPlaceholderElement(focusNode)){
        let focusPlacholderNode =  focusNode.parentElement.closest(".placeholder-text[data-ce-intl-placeholder]")
        let focusNextSibling = focusPlacholderNode.nextSibling;
        if(this.isExtraSpaceNeeded(focusNextSibling)){
          focusPlacholderNode.insertAdjacentHTML('afterend', `<span class="extra-space">&nbsp;</span>`);
        }
      }

      if(event.keyCode===RIGHT_ARROW_KEY && selection.isCollapsed && this.isPlaceholderElement(oldSelectionNode)){
        let placeholderNode = oldSelectionNode.parentElement.closest(".placeholder-text[data-ce-intl-placeholder]");
        let rangeobj = document.createRange();
        let nextSibling = placeholderNode.nextSibling
        rangeobj.setStart(nextSibling, 1)
        rangeobj.setEnd(nextSibling, 1);
        rangeobj.collapse(true);
        selection.removeAllRanges();
        selection.addRange(rangeobj);
        return;
      }

			//*Checking if the selection is from right to left
			if (!position && anchorOffset > focusOffset || position === Node.DOCUMENT_POSITION_PRECEDING){
				backward = true;
			}

			//*If slection start is placeholder element and it is left to right
			if(!backward && this.isPlaceholderElement(anchorNode)){
				anchorOffset = 0; //* Setting to start of the node as the selection could be started from / placed in middle of the placeholder node and vice versa
				selectionContainsPlaceholder = true;
			}

			//*If slection end is placeholder element and it is left to right
			if(!backward && this.isPlaceholderElement(focusNode)){
				focusOffset = focusNode.length; //* Setting to end of the node as the selection could be started from / placed in middle of the placeholder node and vice versa
				selectionContainsPlaceholder = true;
			}

			if(backward && this.isPlaceholderElement(anchorNode)){
				anchorOffset = anchorNode.length;
				selectionContainsPlaceholder = true;
			}

			if(backward && this.isPlaceholderElement(focusNode)){
				focusOffset = 0;
				selectionContainsPlaceholder = true;
			}

			selection.setBaseAndExtent(anchorNode, anchorOffset, focusNode, focusOffset);

			let placeholderNodes = document.querySelector(`#fr-${this.args.langCode}-translation .fr-element`).querySelectorAll('.placeholder-text[data-ce-intl-placeholder]');

			if(!selectionContainsPlaceholder){
				/* eslint-disable-next-line no-unused-vars */
				for(let node of placeholderNodes){
					if(selection.containsNode(node, true)){
						selectionContainsPlaceholder = true;
						break;
					}
				}

			}

			if(!selectionContainsPlaceholder){
				let clearFormatting = document.querySelector('.fr-toolbar [data-cmd="clearFormatting"]')
				clearFormatting && clearFormatting.classList.remove('fr-disabled');
			}
			else{
				document.querySelector('.fr-toolbar [data-cmd="clearFormatting"]').classList.add('fr-disabled');
			}
		})
	}

		eventCriteria(element){
			return element.classList && element.classList.contains("fr-element");
		}

		@action
		delegateEvent(event){

			let targetElement = event.target;
			do {
				if (!this.eventCriteria(targetElement)) continue;
				this.onTextEdit(event);
				return;
			} while( (targetElement = targetElement.parentNode) );
		}

    @action
    onInputChange(updatedContent){
        this.args.onUpdate(this.args.langCode, updatedContent.string);
    }

    @action toggleFroala(){
      this.options = this.froalaOptions;
      this.enableFroala=!this.enableFroala;
    }

    @action
    onDeleteClick(){
        this.args.onDelete(this.args.langCode);
    }

		@action
		onTextAreaChange(event){
			this.args.onUpdate(this.args.langCode, event.target.value);
		}
}

import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { debounce, cancel } from '@ember/runloop';
import { ENTER_KEY, MIN_LENGTH, MAX_LENGTH, DEBOUNCE_DELAY } from 'freshservice/constants/app-components/multiline-text-box';
import { uuid } from 'freshservice/helpers/uuid';
import { next } from '@ember/runloop';

/**

A multiline text box component.
	@class UiComponentsMultilineTextBoxComponent

	*?NOTE: The component has not undergone complete testing and may require adjustments to accommodate different parameter combinations and styles.
	*?Its current development is primarily focused on incorporating the Solution Article Generation Multiline prompt

	@param {String} icon - The icon to display.
	@param {String} placeholder - The placeholder text to display.
	@param {String} label - The label to display.
	@param {Boolean} hasCustomLabel - Whether to show a custom label.
	@param {String} buttonLabel - The label for the search button.
	@param {String} buttonIcon - The icon for the search button.
	@param {Function} searchCallback - The callback function to be called when the search button is clicked.
	@param {Boolean} debounce - Whether to debounce the search callback.
	@param {Number} minLength - The minimum length of the text box.
	@param {Number} maxLength - The maximum length of the text box.
	@param {Boolean} collapseOnFocusOut - Whether to collapse the text box when focus is lost.
	@param {Boolean} searchOnEnter - Whether to search when the Enter key is pressed.
*/
export default class UiComponentsMultilineTextBoxComponent extends Component {
	minLength 					= this.args.minLength || MIN_LENGTH;
	maxLength 					= this.args.maxLength || MAX_LENGTH;
	debounceDelay 			= this.args.debounceDelay || DEBOUNCE_DELAY; //ms
	searchOnEnter 			= this.args.searchOnEnter ?? true;
	collapseOnFocusOut 	= this.args.collapseOnFocusOut ?? true;
	multiLineId 				= this.args.id || `multiline-text-${uuid()}`;
	activeEmberDebounce = null;
	activeEmberNext			= null;
	multiLineTextArea		= null;

	@tracked inputValue = this.args.value || '';

	get multilineWrapperClass(){
		const className = this.collapseOnFocusOut ? `multiline-wrapper absolute-text-box` : "multiline-wrapper";
		return this.args.errorMessage ? `${className} has-error` : className;
	}

	get showButtons(){
		return this.inputValue.length >= this.minLength;
	}

	get rightContentClass(){
		const className = "right-content"
		return this.showButtons ? `${className} show-content`: className;
	}

	autoResize(){
		//*The height of the text box is not properly updated if not set it to 'auto' before setting actual scroll height
		this.multiLineTextArea.style.height = "auto";
		this.multiLineTextArea.style.height = `${this.multiLineTextArea.scrollHeight}px`;
	}

	debounceSearch(){
		this.activeEmberDebounce = debounce(this.onSearch, this.debounceDelay)
	}

	focusMultiLineText(){
		this.multiLineTextArea.focus();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		cancel(this.activeEmberDebounce);
		cancel(this.activeEmberNext);
	}

	@action
	didInsert(element){
		this.multiLineTextArea = element;
		//*Programatically focusing the element below as `autofocus` attribute focus only on page load and does not focus on re-render
		this.args.autoFocus && this.multiLineTextArea.focus();
	}

	@action
	onInput(){
		this.inputValue = this.multiLineTextArea.value;
		this.autoResize();
		this.args.debounce && this.debounceSearch();
	}

	@action
	onBlur(){
		if(this.collapseOnFocusOut){
			this.multiLineTextArea.style.height = 'auto';
		}
	}

	@action
	onFocus(){
		this.autoResize();
	}

	@action
	onSearch(){
		if(this.inputValue && this.inputValue.length>=this.minLength){
			this.args.searchCallback?.(this.inputValue);
		}
	}

	@action
	onClear(){
		this.inputValue = '';
		this.args.clearCallback?.();
		//*Using `next` here as the height is not properly updated after clear action.
		this.activeEmberNext = next(()=>this.focusMultiLineText());
	}

	@action
	handleKeyDown(event){
		if(this.searchOnEnter && event.keyCode===ENTER_KEY && !event.shiftKey){
			event.preventDefault();
			//*Debouncing here as this is a keydown event, there is a chance for user to hold the key
			this.debounceSearch();
		}
	}
}

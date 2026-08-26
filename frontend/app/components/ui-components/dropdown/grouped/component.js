import Component from "@glimmer/component";
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { guidFor } from '@ember/object/internals';

/**
 * <UiComponents::Dropdown::Grouped
		@keyChoices 			= {{ddChoices}} -->> Array of groups. Each group contains manny DD options.
		@selectedChoice		= {{selectedChoice}}
		@placeholder			= {{t 'fs.common.type_search'}}
		@customTop				= {{isToShowHintOnTopOfDD}}
		@isLoading				= {{isloading}} -->> Will be show at top of the DD
		@loadingText			= {{t 'fs.common.loading'}} --> Loading text will shown at top of DD
		@customOption 		= {{true}} --> Custom option rendering for every group
		@customBottom 		= {{true}} --> Show at the bottom of the DD.
		@focusOnLoad 			= {{intialFocus}} --> Focus on input and DD will opened
		@onLoadMore 			= {{fn this.onLoadMore epLevel}} --> Is to show load more option
		@loadMoreText			= {{t 'fs.common.load_more'}} --> This option shown if DD option exceed the container
		@onDropDownClose	= {{fn this.onDropDownClose epLevel}} --> Call back on DD close
		@onSearchInput		= {{fn this.onSearchNotifyInput epLevel}} --> On search text typing callback
		@onUpdate					= {{fn this.onNotifyUpdate epLevel}} --> On option select call back
		@onDelete					= {{fn this.onNotifyDelete epLevel}} --> On option remove call back
		as |ddGrouped|>
		<ddGrouped.top>
			<div class="limit-error">{{t 'fs.on_call_schedule.shift.escalation_path.limit_error' count=this.maxMemberCount}}</div>
		</ddGrouped.top>
		<ddGrouped.option as |option|>
			{{#if (eq option.group.name 'AGENTS')}}
				<div class="name"> {{option.data.name}} </div>
				<div class="email btn-link"> {{option.data.email}} </div>
			{{else}}
				<div class="name"> {{option.data.text}} </div>
			{{/if}}
		</ddGrouped.option>
		<ddGrouped.bottom>
			{{t 'fs.on_call_schedule.shift.escalation_path.searchHelp'}}
		</ddGrouped.bottom>
	</UiComponents::Dropdown::Grouped>
 */

export default class UIDropdownGroupComponent extends Component {

	dropdownDOMRef = null;
	inputDOMRef = null;
	horizontalPositionDropdown = "auto";
	verticalPositionDropdown = "auto";
	parentDomId = guidFor({});

	@tracked searchText = "";
	@tracked isContainerFocus = false;

	setElement(domRef, args){
    let thisComponent = args[0];
    let elementName = args[1];
		let callOnInsertFn = args[2];
    thisComponent[elementName] = domRef;
		callOnInsertFn.call(thisComponent);
  }

	focusInputDOM() {
		this.args.focusOnLoad && this.inputDOMRef.focus();
	}
	
	@action
	handleKeyUp(e) {
		/**
		 * This is added to stop the space bar key action from dropdown and 
		 * execute in the input text box. If this is not added, the textbox becomes
		 * empty when space bar is pressed and the focus goes to the parent element from
		 * the input box.
		 */
		if(e.keyCode === 32){
			return e.stopImmediatePropagation();
		}
	}

	@action
	registerAPIBasicDropDown(dropdown) {
		if (dropdown) {
			this.dropdownDOMRef = dropdown;
			this.args.registerAPI?.(dropdown);
		}
	}

	@action
	onDropDownChoiceSelect() {
		if (this.args.closeOnSelect) {
			this.dropdownDOMRef.actions.close();
		} else {
			this.inputDOMRef.focus();
		}
		this.args.onUpdate?.(...arguments);
		this.searchText = "";
	}

	@action
	onChoiceMouseEnter(e) {
		e.target.setAttribute('data-current', true);
	}

	@action
	onChoiceMouseLeave(e) {
		e.target.setAttribute('data-current', false);
	}

	@action
	onSearchInputFocusIn() {
		this.isContainerFocus = true;
		this.dropdownDOMRef.actions.open();
	}

	@action
	onSearchInputFocusOut() {
		this.isContainerFocus = false;
	}

	@action
	onDropDownOpen() {
		this.args.onDropDownOpen?.();
	}

	@action
	onDropDownClose() {
		this.args.onDropDownClose?.();
		this.searchText = "";
	}

	@action
	calculatePosition($trigger, $dropdown, nullObj, position) {
		//TODO: Calc the this.verticalPositionDropdown
		return position;
	}

	@action
	onContainerFocusOut() {
		this.dropdownDOMRef.actions.close();
	}

}

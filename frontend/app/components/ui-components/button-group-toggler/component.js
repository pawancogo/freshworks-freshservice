/**
 * USAGE OF THE COMPONENT
 * buttonsArray   : Array of objects { id: 1, text: 'Button label', icon: 'icon-name' }
 * onButtonToggle : Callback of the button click event
 * defaultBtnId   : Active button id sent from parent component
 * parentHasButtonToggleControl : Set it to true if you want to control the active button from parent component(like in ticket list -> on view change)
 * 
 **/

import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { action } from '@ember/object';

export default class UiComponentsButtonGroupToggler extends Component {
	@tracked activeButtonId = this.args.defaultBtnId;
	parentHasButtonToggleControl = this.args.parentHasButtonToggleControl;

	constructor() {
		super(...arguments);

		assert(
			`'buttonsArray' is required to render 'button-group-toggler'`,
			isPresent(this.args.buttonsArray)
		);
	}

	@action
	onButtonToggle(button) {
		if(!this.parentHasButtonToggleControl) {
			this.activeButtonId = button.id;
		}
		this.args.onButtonToggle?.(button);
	}

	@action
	onBtnChangeFromParent(buttonId) {
		this.activeButtonId = buttonId;
	}

}

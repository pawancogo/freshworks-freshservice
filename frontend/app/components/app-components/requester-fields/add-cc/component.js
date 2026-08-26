import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { guidFor } from '@ember/object/internals';

export default class addCC extends Component {
	elementId = guidFor({});
	@tracked toggleState = false;

	get btnName() {
		return this.toggleState ? 'hide-cc-btn' : 'add-cc-btn';
	}

	get btnIntlKey() {
		return `fs.form.${this.toggleState ? 'hide_cc' : 'add_cc'}`;
	}

	@action 
	toggle(e){
		e.preventDefault();
		this.toggleState = !this.toggleState;
	}
}
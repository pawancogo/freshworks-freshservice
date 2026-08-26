import Component from '@glimmer/component';
import { set, action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { next } from '@ember/runloop';
import { guidFor } from '@ember/object/internals';

export default class UiToggleSwitchComponent extends Component {
	disabled = false;
	//previousValue is used to track the user changes and based on the value , when the next loop is run, the value is updated
	previousValue = this.args.value;
	
	@tracked checked = this.args.value;

	get labelId() {
		let id = this.args.id ? this.args.id : guidFor(this);
		return  `toggle-switch-${id}`;
	}

	@action
	onChange(ev) {
		let checked = ev.target.checked;
		this.checked = checked;
		this.args.onchange(checked);
		next(this, function() {
			if(this.args.value === checked){
				this.previousValue = checked;
			}
		});
	}

	@action
	onEnter(ev) {
		let checked = ev.target.checked;
		if(ev.code === 'Enter') {
			this.checked = !checked;
			this.args.onchange(checked)
			next(this, function() {
				if(this.args.value === checked){
					this.previousValue = checked;
				}
			});
		}
	}

	@action
	click(ev) {
		set(ev.target, 'data-toggle-switch', true);
	}
	
	@action
	valueChange(checked,val){
		if(val !== this.previousValue){
			return val;
		}
			return checked;
	}

	onchange() {
	}
}

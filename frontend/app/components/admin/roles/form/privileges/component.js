import Component from '@glimmer/component';

export default class PrivilegesComponent extends Component {
	constructor() {
		super(...arguments);
	}

	get form() {
		return this.args.form;
	}
	get showInfoMap(){
		return this.args.showInfoMap;
	}
	
    
}

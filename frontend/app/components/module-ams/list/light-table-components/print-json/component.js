import Component from "@glimmer/component";
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import htmlEscape from 'freshservice/utils/html-escape';

export default class ModuleAmsListLightTableComponentsPrintJsonComponent extends Component {
	
	@tracked stripText = false;

	get formattedValue() {
		let json = "";
		for (let key in this.args.value) {
			json += `${htmlEscape(key)}: ${htmlEscape(this.args.value[key])}<br><br>`;
		}
		return json || '-';
	}
	
	@action
	onExpand(){
		this.stripText = true;
	}

	@action
	onCollapse(){
		this.stripText = false;
	}
}

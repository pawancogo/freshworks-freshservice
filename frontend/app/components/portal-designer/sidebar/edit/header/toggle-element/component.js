import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { MAPPING_PORTAL_KEYS } from 'freshservice/constants/portal-designer';

export default class ToggleElementComponent extends Component {
	@service('portal-builder') builder;
	@service intl;

	property = this.args.inputValue;
	@tracked hasError = false;
	@tracked errorMessage = "";

	@action
	onTextChange(object, property, text){
		if(this.args.className == "portal-name")
			this.validateCompanyName(text);

		if(this.args.className == "helpdesk-number"){
			this.updateIconInPortal(text);
		}
		if(this.args.className == "helpdesk-number" || !this.hasError){
			this.builder.sendToPortal({
				type: 'updateTextWithClass',
				className: this.args.className,
				text: text
			});

			this.builder.updatePortalDetails({
				key: MAPPING_PORTAL_KEYS[this.args.className].name,
				value: text
			});
		}
		
	}

	updateIconInPortal(text){
		let type = (text.trim().length > 0) ? 'updateClassList' : 'removeClassList';
		this.builder.sendToPortal({
			type: type,
			className: 'helpdesk-number',
			value: 'ficon-phone'
		});
	}

	@action
	didInsert(){
		if(this.args.className == 'helpdesk-number' && !this.args.checked){
			this.builder.sendToPortal({
				type: 'updateAttributeWithClass',
				className: this.args.className,
				attrName: 'style',
				attrValue: 'display: none'
			});
		}
		if(this.args.className == 'portal-name'){
			this.validateCompanyName(this.args.inputValue);
		}
	}

	validateCompanyName(text){
		this.hasError = text.length == 0  || text.length > 255;
		if(this.hasError){
			this.errorMessage =  (text.length == 0) ? this.intl.t('fs.validation.required') : this.intl.t('fs.validation.max_length_validation', { max_length: 255 });
		}
		this.builder.currentModel.hasError = this.hasError;
	}
	
}

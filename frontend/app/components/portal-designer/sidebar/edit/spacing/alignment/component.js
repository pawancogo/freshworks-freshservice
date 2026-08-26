import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';


export default class AlignmentComponent extends Component {
	@service('portal-builder') builder;

  alignmentOptions = ['left', 'center', 'right'];
	@tracked alignment = this.args.alignment;

	@action
	onClick(align) {
		let oldValue = this.alignment;
		let newValue = align

		this.builder.sendToPortal({
			type: 'replaceClassAttributeValue',
			ceId: this.builder.selectionData.id,
			oldvalue: oldValue,
			newvalue: newValue
		});
		this.alignment = align

		this.builder.replaceAttributeValue({
			template: this.builder.templateName,
			elementId: this.builder.selectionData.id,
			attributeName: 'class',
			oldValue: oldValue,
			newValue: newValue
		});
	}

	@action
	updateAlignment(){
		this.alignment = this.args.alignment;
	}
}

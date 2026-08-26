import CustomField from 'freshservice/models/custom-field';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MSPCustomField extends CustomField {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	get optionLabelPath() {
		if(this.isLookupField) {
			return 'value';
		} else {
			return 'label';
		}
	}
}


import { isPresent } from '@ember/utils';
import { isObjectEmpty } from 'freshservice/utils/common';

const serializePlanningFields = (planningFields, obj = {}) => {
	const hasValue = (serializedValue) => (isPresent(serializedValue.description) ||
	 isPresent(serializedValue.attachments) ||
	 isPresent(serializedValue.shared_attachments));

	let key, value;
	for ([key, value] of Object.entries(planningFields)) {
		if (key === 'custom_fields' ) {
			if (isPresent(planningFields[key])) {
				const customFields = serializePlanningFields(planningFields[key]);

				if (!isObjectEmpty(customFields))obj[key] = customFields;
			}
		} else {
			value = value.serialize();

			if (hasValue(value)) obj[key] = value;
		}
	}
	return obj;
}

export { serializePlanningFields };

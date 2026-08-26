import {
	SHADOW_FIELD_PREFIX,
	SHADOW_FIELDS,
	FIELD_LABELS,
	FIELD_LABELS_MSP
} from 'freshservice/constants/business-object-constants';

/**
 * ember-light-table Row extends ObjectProxy; bare field names can shadow the payload.
 * Use a non-user-typable prefix on valuePath; {@link applyShadowFieldAliases} mirrors keys on each row.
 */
export function getSafeFieldName(fieldName) {
	return SHADOW_FIELDS.includes(fieldName)
		? `${SHADOW_FIELD_PREFIX}${fieldName}`
		: fieldName;
}

export function applyShadowFieldAliases(structuredRecord, sourceData) {
	Object.keys(sourceData).forEach((fieldName) => {
		const safeFieldName = getSafeFieldName(fieldName);
		if (safeFieldName !== fieldName) {
			structuredRecord[safeFieldName] = sourceData[fieldName];
		}
	});
}

export function fieldLabelsForAccount(mspPluginEnabled) {
	return mspPluginEnabled
		? { ...FIELD_LABELS, ...FIELD_LABELS_MSP }
		: FIELD_LABELS;
}

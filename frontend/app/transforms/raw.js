import Transform from '@ember-data/serializer/transform';

export default class Raw extends Transform {
	serialize(deserializedData, options) {

		// Used in the cases where value is bound from a multiselect,
		// which sends options in the format [{value: 'option1', ...}]
		// that needs to be mapped as ['option1, ...'], while saving.
		if (options.for === 'multiSelect') {
			deserializedData = deserializedData.map(tag => tag.value);
		}

		// Used in cases where tags response is of id,name pair
		// which sends options in the format [{value: 'option1', ...}]
		// that needs to be mapped as ['option1, ...'], while saving.
		if (options.for === 'idNamePair') {
			deserializedData = deserializedData.map(tag => tag.value);
		}

		return deserializedData;
	}

	deserialize(serializedData, options) {

		// Used in the cases where value is bound to a multiselect,
		// which expects options in the format [{value: 'option1', ...}] instead of ['option1, ...']
		if (options.for === 'multiSelect') {
			serializedData = serializedData.map(tag => ({ value: tag }));
		}

		// Used in cases where tags response is of id,name pair
		// which expects options in the format [{value: 'option1', ...}]
		if (options.for === 'idNamePair') {
			serializedData = serializedData.map(tag => ({value: tag.name}));
		}

		return serializedData;
	}
}

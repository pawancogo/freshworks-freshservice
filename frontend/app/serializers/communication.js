import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class CommunicationSerializer extends ApplicationSerializer.extend(
	EmbeddedRecordsMixin
) {
	// `attrs` controls deserialization (response from server)
	attrs = {
		communicationChannels: {
			serialize: 'records',
			deserialize: 'records',
		},
	};

	// Override `serialize` to control how the payload is sent during a POST request
	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		// Change 'communication_channels' to 'channels' for the outgoing payload
		if (json.communication_channels) {
			json.channels = json.communication_channels;
			delete json.communication_channels;
		}

		return json;
	}

	// Normalization for the creation response
	normalizeCreateRecordResponse(store, ModelClass, payload, id, requestName) {
		if (payload.id) {
			id = payload.id; // Assign the id from the payload
			payload = { communication: payload }; // Wrap payload in 'communication' object
		}

		return super.normalizeCreateRecordResponse(
			store,
			ModelClass,
			payload,
			id,
			requestName
		);
	}
}

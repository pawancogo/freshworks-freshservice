const serializeAttachments = (payloadJson) => {
	let json = { ...payloadJson };

	if (Array.isArray(json.attachment_ids)) {
		if (json.attachment_ids.length) {
			// `[].map(parseInt)` doesn't work as expected in Javascript. So always use `[].map((x) => parseInt(x))`
			// Ref: https://medium.com/dailyjs/parseint-mystery-7c4368ef7b21
			
			let ids = json.attachment_ids.map((id) => parseInt(id));
			json.attachments = ids;
			delete json.attachment_ids;
		} else {
			delete json.attachment_ids;
		}
	}

	if (Array.isArray(json.shared_attachment_ids)) {
		if (json.shared_attachment_ids.length) {
			json.shared_attachments = json.shared_attachment_ids.map((id) =>
				parseInt(id)
			);
		}
		delete json.shared_attachment_ids;
	}

	// passing empty array to server failing the request
	if (
		Array.isArray(json.cloud_attachments) &&
		json.cloud_attachments.length === 0
	) {
		delete json.cloud_attachments;
	}

	return json;
};

export { serializeAttachments };

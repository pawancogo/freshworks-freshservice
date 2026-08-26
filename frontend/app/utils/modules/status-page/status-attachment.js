/**
 * This method is used to serialize the status attachments
 * @param {Object} json
 * @param {Array<string>} attrs
 */
const serialize = (json, attrs) => {
	attrs.forEach((attr) => {
		const attachment = json[attr];
		const attachmentId = attachment ? attachment.id : null;
		json[attr] = { id: attachmentId };
	});
}

/**
 * This method is used to normalize the status attachments
 * @param {Object} fieldHash
 * @param {Array<string>} attrs
 */
const normalize = (fieldHash, attrs) => {
	attrs.forEach((attr) => {
		const attachment = fieldHash[attr];
		if(attachment && !attachment.id) {
			fieldHash[attr] = null;
		}
	});
}

/**
 * @param {Ember model} model
 * @param {Object} attachments -> Eg: {logo: {id: 1, currentId: 2}}
 */
function rollbackAttachments(model, attachments) {
	Object.keys(attachments).forEach((attachmentName) => {
		const attachment = attachments[attachmentName];
		if(!attachment.id) {
			model.set(attachmentName, null);
		} else if(attachment.id != attachment.currentId) {
			model.set(attachmentName, this.store.peekRecord('status-attachment', attachment.id));
		}
	});
}

export default {
	serialize,
	normalize,
	rollbackAttachments
};

import Model, { attr, belongsTo } from '@ember-data/model';
import { hasMany } from 'ember-data/relationships';
import { memberAction } from "ember-api-actions";

// TODO: To be moved into constant file later
const SOURCE_MAPPING = {
	0: 'email',
	1: 'form',
	2: 'note',
	3: 'status',
	4: 'meta',
	5: 'feedback',
	6: 'forward_email',
	7: 'document'
};

export default class ConversationModel extends Model {
	@attr('string', { defaultValue: "" }) body;
	@attr('string') bodyText;
	@attr('string') fromEmail;
	@attr('string') supportEmail;
	@attr('string') quotedTextHtml;
	@attr('boolean') incoming;
	@attr('boolean') private;

	@attr('number') source;
	@attr('number') userId;
	@attr('number') ticketId;

	@attr() bccEmails;
	@attr() ccEmails;
	@attr() toEmails;
	@attr() droppedCcEmails;

	@attr('boolean') addToRelated;
	@attr('boolean') sendSurvey;
	@attr('boolean') sendSmLink;
	@attr('boolean') responseSuggested;
	@attr('boolean') ackGenerated;
	@attr('boolean') moreInfoGenerated;
	@attr('boolean') followupGenerated;
	@attr('boolean') resolutionGenerated;

	@hasMany('attachment', {async: false, inverse: null}) attachments;
	@hasMany('cloudFile', {async: false, inverse: null}) cloudFiles;

	@attr('string') noteType;
	@attr() user;

	@attr() surveyResult;
	@attr() phoneCallData;
	@attr() meta;

	@attr('string') cannedResponse;
	@attr('string') solution;
	@attr('string') signature;
	@attr('string') template;
	@attr('string') quotedText;
	@attr('boolean') emailConversationFailure;
	@attr('string') detectedLang;
	/**
	 * `translatedLang` indicates the language into which the conversation was translated before sending.
	 * Translation occurs when it differs from the ticket language.
	 */
	@attr('string') translatedLang;

	@belongsTo('requested-document', { async: false }) requestedDocument;

	get sourceType() {
		return SOURCE_MAPPING[this.source];
	}

	get type() {
		let sourceType = this.sourceType;
		let isPrivate = this.private;
		let isIncoming = this.incoming;

		if (sourceType === 'note' && isPrivate) {
			return "private-note";
		} else if (sourceType === 'note' && isIncoming) {
			return "requester-response";
		} else if (sourceType === 'note' && !isPrivate) {
			return "public-note";
		} else if (sourceType === 'forward_email') {
			return "forward"
		} else {
			return "agent-response"
		}
	}
	@attr('date', { readOnly: true }) createdAt;
	@attr('date', { readOnly: true }) updatedAt;

	@belongsTo('ticket') ticket;

	forwardTemplate = memberAction({
		'path': 'forward-template',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	privateNoteForwardTemplate = memberAction({
		'path': 'private-forward-template',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	privateNoteReplyTemplate = memberAction({
		'path': 'private-reply-template',
		'type': 'GET',
		'urlType': 'findRecord'
	});

	delete = memberAction({
		'path': 'delete',
		'type': 'Delete',
		'urlType': 'findRecord'
	});

	restore = memberAction({
		'path': 'restore',
		'type': 'PATCH',
		'urlType': 'findRecord'
	});

}

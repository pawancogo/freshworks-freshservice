import { attr, belongsTo, hasMany} from '@ember-data/model';
import { validator, buildValidations } from 'ember-cp-validations';
import { fragment } from 'ember-data-model-fragments/attributes';

import TrackRelationshipBase from './base/track-relationship-base';
import { computed } from '@ember/object';

const STATE_MAPPING = {
	'active': 1,
	'inactive': 0
};

let Validations = buildValidations({
  name: validator('presence', true)
});

export default class DocumentTemplateModel extends TrackRelationshipBase.extend(Validations) {
	@attr('string') name;
	@attr('string') description;
	@attr('string') state;

	@attr('number') workspaceId;
	@belongsTo('workspace', { async: true }) workspace;
	@hasMany('itilAttachment', { async: false, inverse: null }) attachments;
	@fragment('fragments/document-template-form', {
		defaultValue() {
			return {
				fields: [],
				deleted_field_ids: []
			};
		}
	}) form;

	@attr('raw') signatureInfo;
	@attr('boolean') srLinked;
	@attr('boolean') restricted;
	@attr('raw') firstServiceItem;
	@attr('number') serviceItemsCount;
	@attr('number') esignAppId;
	@attr('number') resolvedEsignAppId;
	@attr('raw') pdfAttachment;
	@attr('array') placeholders;
	@attr('number') storageAppId;
	@attr('string', { defaultValue: '' }) storageRootFolder;
	@attr('raw') storageConfig;
	@attr('boolean') deleteDocumentsOnTicketDelete;

	/**
	 * State transformed to be used by the component
	 */
	@computed('state')
	get transformedState() {
		return STATE_MAPPING[this.state];
	}
}

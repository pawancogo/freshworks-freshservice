import { attr, hasMany } from '@ember-data/model';
import { A } from '@ember/array';
import TrackRelationshipBase from './base/track-relationship-base';

export default class PlanningFieldModel extends TrackRelationshipBase {
	@attr('string') name;
	@attr('string') description;
	@attr('string') descriptionText;
	@attr('string') placeholder;
	@attr('string') helptext;
	@attr('raw', { defaultValue: () => A([]) }) sharedAttachmentIds;
	@hasMany('attachment', { async: false, inverse: null }) attachments;
}
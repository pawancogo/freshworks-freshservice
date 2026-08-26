import Model, { attr, hasMany, belongsTo } from '@ember-data/model';

export default class CannedResponse extends Model {
	@attr('string') title;
	@attr('string') content;
	@attr('string') contentHtml;
	@attr('number') folderId;
	@attr('boolean', { defaultValue: false }) hasValidationErrors;
	@belongsTo('canned-response-folder') folder;
	@belongsTo('workspace', { async: false }) workspace;
	@hasMany('workspace', { async: false }) workspaces;
	@hasMany('attachment') attachments;
}

/*
	NOTE: This is a global model where-ever notes are consumed
*/

import Model, { attr } from '@ember-data/model';

import { A } from '@ember/array';
import { hasMany, belongsTo } from '@ember-data/model';

export default class NoteModel extends Model {
	// general
	@attr('raw', { defaultValue: () => A([]) }) notifyEmails;
	@attr('string', { defaultValue: '' }) body;
	@attr('date', { readOnly: true }) createdAt;

	@attr() user;
	@attr('number') userId;
	@attr() meta;
	@attr('boolean') private;

	// attachments & cloudAttachments
	@hasMany('attachment', { async: false, inverse: null }) attachments;
	@hasMany('cloudFile', { async: false, inverse: null }) cloudFiles;
	@attr('raw', { defaultValue: () => A([]) }) cloudAttachments;

	// relationships
	@belongsTo('problem', { async: false }) problem;
}
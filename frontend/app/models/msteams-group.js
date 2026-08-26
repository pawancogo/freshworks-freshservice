import Model, { attr, belongsTo } from '@ember-data/model';

export default class MsteamsGroupModel extends Model {
	@attr name;
	@attr('boolean') isWhitelisted;
	@belongsTo('msteams-group-parent') msteamsGroupParent;
}

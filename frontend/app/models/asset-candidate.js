import Model, { attr } from '@ember-data/model';
import { belongsTo } from 'ember-data/relationships';
import { memberAction } from "ember-api-actions";

export default class AssetCandidateModel extends Model {

	/**
	 * @description:  Mapped service id to this potential service
	 * @type: Number
	 */
	@attr('number') assetId;

	/**
	 * @description: Used to check whether its a dismissed service or not
	 * @type: Boolean
	 */
	@attr('boolean') deleted;

	/**
	 * @description: Name of the potential service which got generated
	 * @type: String
	 */
	@attr('string') discoveredAssetName;

	/**
	 * @description: metadata
	 * @type: Object
	 */
	@attr('raw') meta;

    /**
	 * @description: Integration id mapped to this potential service
	 * @type: Number
	 */
	@attr('number') sourceId;

    /**
	 * @description: Type of the integration
	 * @type: Number
	 */
	@attr('number') sourceType;

	@attr('date') createdAt;

	@belongsTo('integration') integration;

	@attr('number') workspaceId;

	dismiss = memberAction({
		'path': 'dismiss',
		'type': 'delete',
		'urlType': 'findRecord'
	});

	approve = memberAction({
		'path': 'associate-asset',
		'type': 'PUT',
		'urlType': 'findRecord'
	});
}

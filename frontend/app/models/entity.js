import Model from '@ember-data/model';

/**
 * NOTE:
 * This model will not have data on its own. This is mainly used for Article Table.
 * All the data from the API for entities get will stored in article or folder model using `type` key for polymorphism
 * The data will directly from the store query / findAll will be used by the component mainly for the table content order
 * The records returned from the store query / findAll will be an array of Folder and Article records
 *
 * Reference URLS:
 * API: https://confluence.freshworks.com/pages/viewpage.action?spaceKey=FRES&title=Enhancing+Folder+Hierarchy+Latest+Tech+Design
 * Ember Polymorphism: https://guides.emberjs.com/v3.28.0/models/relationships/#toc_polymorphism
 */

const EMPTY_VALUE = '--';

export default class EntityModel extends Model {
	get title() {
		return this.displayName || this.name;
	}

	get views() {
		return EMPTY_VALUE;
	}

	get thumbsUp() {
		return EMPTY_VALUE;
	}

	get thumbsDown() {
		return EMPTY_VALUE;
	}

	get author() {
		return { name: EMPTY_VALUE };
	}

	get insertedIntoTickets() {
		return EMPTY_VALUE;
	}

	get folderName() {
		return EMPTY_VALUE;
	}
}

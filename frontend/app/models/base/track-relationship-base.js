import Model from '@ember-data/model';

// Dirty tracking is currently not implemented for relationship changes in ember-data.
// Because of this, we have used an ember internal API "becomeDirty" in multiple places in our product to set the model as dirty when a relation is changed
// This API support got removed on version 3.28 of ember
// So have added a base-model which overrides the hasDirtyAttributes to consider becomeDirty API.
export default class trackRelationshipBase extends Model {

	// Can be used directly from components for setting relationshipData along with making the model dirty
	setRelationshipData(attributeName, data) {
		this[attributeName] = data;
		this.send('becomeDirty');
	}

	get hasDirtyAttributes() {
		return super.hasDirtyAttributes || this._internalModel.currentState.isDirty;
	}
}
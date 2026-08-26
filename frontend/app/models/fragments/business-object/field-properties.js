import attr from 'ember-data/attr';
import Fragment from 'ember-data-model-fragments/fragment';
import { alias } from '@ember/object/computed';

/**
 Field Properties Model

 @description: This model represents the options of the dropdown or lookup field associated
 @module Models
 @public
 */

export default Fragment.extend({
    /**
     * @description: ID of the field selected
     */
    field_id: attr(),
    /**
     * @description: ID of the source selected 
     */
    source_id: attr(),
    /**
     * @description: ID of Custom Object inside a Lookup dropdown option
     */
    custom_object_id: attr(),
    /**
     * @description: ID of the Catalog Item if  
     *               Service Request is selected
     */
    catalog_item_id: attr(),
    /**
     * @description: Name of the field selected
     */
    field_name: attr('string'),
    /**
     * @description: Name of the source selected
     */
    source_name: attr('string'),
    /**
     * @description: Id to identifier which type - lookup, dropdown or dependent dropdown
     */
    field_type: attr(),
    /**
     * @description: To differeniate between standard and custom lookup field type
     */
    lego_related_object_type: attr('string'),
    /**
     * @description: True for primary identity field
     */
    _primary: attr('string'),



    // Aliases for the above attributes
    sourceId: alias('source_id'),
    lookupCOId: alias('custom_object_id'),
    fieldId: alias('field_id'),
    sourceName: alias('source_name'),
    fieldName: alias('field_name'),
    fieldType: alias('field_type'),
    catalogItemId: alias('catalog_item_id')
});

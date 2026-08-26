import FormField from 'freshservice/models/form-field';
import attr from 'ember-data/attr';

export default class AssetFormFieldModel extends FormField {
    @attr('boolean', { defaultValue: true }) retainPropType;
    @attr('boolean', { defaultValue: true }) restrictCustomDateRange;
    @attr() labelOptions;
}

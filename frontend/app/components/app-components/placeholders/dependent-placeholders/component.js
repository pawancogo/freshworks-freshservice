import Component from '@glimmer/component';
import { A } from '@ember/array';
import { USER_LOOKUP_DATASOURCES } from 'freshservice/constants/app-components/placeholders';
import { DYNAMIC_PLACEHOLDERS_DROPDOWN_TICKET_FORM_FIELDS } from 'freshservice/constants/ticket';
export default class AppComponentsPlaceholdersDepedentPlaceholdersComponent extends Component {
  customFieldsRegex = /cf_(.*)/;

  get dependentPlaceholders() {
    let placeholder = this.args.placeholderItem;
    if(placeholder.placeholders) return placeholder.placeholders; // Below logic is specific to ticket form fields. So if static dependent placeholders are present then return those directly.
    let dependentPlaceholdersList = A([]);
    if (placeholder.nestedFields.length) {
      const isPlaceholderInArray = (placeholder) => {
        return DYNAMIC_PLACEHOLDERS_DROPDOWN_TICKET_FORM_FIELDS.some(
          (field) => field.name === placeholder.name
        );
      };
      placeholder.nestedFields.forEach((field)=> {
				/*
				 * Appending the _def suffix to the field name for dynamic placeholders
				 * because changes to the ticket form fields API cannot be made from the backend.
         * TODO: [FS-208503] Currently this change is made for ticket related fields, Need to handle commonly to support for other modules
				*/
        const fieldName = isPlaceholderInArray(placeholder) ? `${field.name}_def` : field.name;
        dependentPlaceholdersList.pushObject({
          value: `{{ticket.${this.customFieldsRegex.exec(fieldName)?.[1] || fieldName}}}`,
          label: field.label
        })
      });

    }
    else if(placeholder.lookupConfig.data_source) {
      dependentPlaceholdersList.pushObject({
        value: `{{ticket.${this.customFieldsRegex.exec(placeholder.name)?.[1] || placeholder.name}_id}}`,
        label: `${placeholder.label} id`
      })
      let isLookupConfig = this.isLookupField(placeholder.lookupConfig.data_source);
      if(isLookupConfig) {
        dependentPlaceholdersList.pushObject({
          value: `{{ticket.${this.customFieldsRegex.exec(placeholder.name)?.[1] || placeholder.name}_email}}`,
          label: `${placeholder.label} email`
        })
      }
    }
    return dependentPlaceholdersList;   
  }

  isLookupField(lookupConfig) {
    return USER_LOOKUP_DATASOURCES.includes(lookupConfig);
  }
}
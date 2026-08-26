import { capitalize } from '@ember/string';
import { CLIENT_ERROR_CODES, CLIENT_STATES } from 'freshservice/constants/clients/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { LIST_VIEW_CHECK_BOX_OPTIONS } from 'freshservice/constants/filter-fields-options';
import { handleFormSubmitFailure } from 'freshservice/utils/form-field-utils/common';

const handleFormFailure = (flashMessages, intl, errorResponse, formFieldsHash = {}) => {
  const errors = errorResponse?.errors || [];
  const mappedEmailDomainError = errors?.find(
    (error) => error.code === CLIENT_ERROR_CODES.MAPPED_EMAIL_DOMAIN || error.detail?.code === CLIENT_ERROR_CODES.MAPPED_EMAIL_DOMAIN
  );

  if (mappedEmailDomainError) {
    flashMessages.danger(mappedEmailDomainError.detail.message ?? mappedEmailDomainError.message);
    return;
  }

  const duplicateValueErrors = errors?.filter(
    (error) => error.code === CLIENT_ERROR_CODES.DUPLICATE_VALUE || error.detail?.code === CLIENT_ERROR_CODES.DUPLICATE_VALUE
  );

  if (duplicateValueErrors.length) {
    duplicateValueErrors.forEach((error) => {
      const field = error.field || error.detail?.field;
      flashMessages.danger(`${capitalize(field?.split('_').join(' '))} ${intl.t('fs.validation.duplicate_value')}`);
    });
    return;
  }
  // generic handling
  /* istanbul ignore next */
  handleFormSubmitFailure(
    flashMessages,
    intl,
    errorResponse,
    formFieldsHash
  );
}

/**
 * Generates a query hash for fetching tickets associated with a specific contact.
 *
 * @param {Object} params - The parameters for generating the query hash.
 * @param {number} params.contactId - The ID of the contact.
 * @param {number} [params.workspaceId=1] - The ID of the workspace (default is 1).
 * @param {string} [params.contactName=''] - The name of the contact (default is an empty string).
 * @returns {Array<Object>} An array of query conditions for filtering tickets.
 * @returns {Object}[].value - The value for the query condition.
 * @returns {string}[].condition - The field to apply the condition on.
 * @returns {string}[].operator - The operator to use for the condition.
 * @returns {string}[].type - The type of the condition.
 */
function generateTicketsForContactQueryHash({
  contactId,
  workspaceId = 1,
}) {
  return [
    {
      value: workspaceId,
      condition: "workspace_id",
      operator: "is",
      type: "default",
    },
    {
      value: [
        {
          id: contactId,
        },
      ],
      condition: "requester_id",
      operator: "is_in",
      type: "default",
    },
  ];
}

/**
 * Generates portal field check messages and metadata based on the comparison
 * of old and new portal values.
 *
 * @param {Object|null} oldPortalValue - The previous portal value object or null if none exists.
 * @param {Object|null} newPortalValue - The new portal value object or null if it is being removed.
 * @param {Object} intl - The internationalization object used for translating messages.
 * @returns {Object} An object containing the following properties:
 *   @property {string[]} messages - An array of localized messages describing the portal field changes.
 *   @property {string} type - The type of message, e.g., 'info', 'warning', or 'error'.
 *   @property {string} iconClass - The CSS class for the icon associated with the message type.
 */
function getPortalFieldChecks(oldPortalValue, newPortalValue, client, intl) {
	let messages = [];
	let type = null;
	let iconClass = null;
  const isClientActive = client.state === CLIENT_STATES.active;

	if (oldPortalValue == null) {
		const domain = newPortalValue?.name;
    messages = [];
    // When transitioning from no prior portal configuration to a newly assigned portal, 
    // provide an informational message to guide the user about the implications of this change.
    if (isClientActive) {
      messages.push(
        intl.t('fs.clients.map_support_portal.info_message', {
          domain,
        })
      );
      type = 'info';
      iconClass = 'fill-color-semantic';
    }
	} else {
		const domain = oldPortalValue?.name || '';
		const isOldOnlyDedicated = oldPortalValue?.workspacesCount === 1;
    const isOldDefault = oldPortalValue?.mainPortal;
    
    // When the previous portal configuration represents a dedicated portal that is not the default,
    // it signifies a critical transition where the portal may be subject to removal. 
    // This scenario warrants an error message to clearly communicate the potential impact on the client's setup.
		if (isOldOnlyDedicated && !isOldDefault) {
			messages.push(
				intl.t('fs.clients.map_support_portal.alert_message1', {
					domain,
				})
			);
      type = 'error';
      iconClass = 'fill-col-danger';
		} else {
      // For non-dedicated portals, treat this as a transitional warning to inform the user of potential implications.
      type = 'warning';
      iconClass = 'fill-color-semantic-warning';
    }

    // if the new portal is null add warning message 
    // otherwise if the value is present and the client is active add logout warning message
		if (newPortalValue === null) {
			isClientActive && messages.push(
				intl.t('fs.clients.map_support_portal.warning_message', {
					domain,
				})
			);
		} else {
			const newDomain = newPortalValue?.name;
			isClientActive && messages.push(
				intl.t('fs.clients.map_support_portal.alert_message2', {
					domain,
					new_domain: newDomain,
				})
			);
		}
	}

  return {
      messages,
      type,
	    iconClass
  }
}

const updateFilterFieldOptions = (schema, intl) => {
  schema.fields.forEach((field) => {
    field.allowNull = false;
    if (field.inputType === 'checkbox-field') {
      field.inputType = "power-select-field"
      field.getChoices = translatePaths(LIST_VIEW_CHECK_BOX_OPTIONS, intl);
      field.optionLabelPath = "label"
      field.optionValuePath = "value"
      field.placeholder = intl.t("fs.common.select")
      field.searchEnabled = false
      field.renderInPlace = true
    }
  });
}

const allowedFilterDomTypes = [
  'dropdown_blank',
  'dropdown',
  'checkbox',
  'date'
];

const filerCustomFields = (customFields) => {
  return customFields.filter((field) => {
    return (
      field.visible &&
      allowedFilterDomTypes.includes(field.dom_type)
    );
  });
}

function generateFieldMappingPayload(fileContent, fileObj) {
  return {
    content: fileContent,
    content_updated_at: parseInt(fileObj.lastModified, 10),
    content_file_name: fileObj.name,
    content_file_size: fileObj.size,
    content_type: fileObj.type
  }
}

export {
  handleFormFailure,
  generateTicketsForContactQueryHash,
  getPortalFieldChecks,
  updateFilterFieldOptions,
  filerCustomFields,
  generateFieldMappingPayload
};

(function($) {
	/**
	 * Service for managing field validation configuration in custom forms.
	 * Handles communication with React MFE for validation UI and backend API for expression validation.
	 * 
	 * @constructor
	 * @param {Object} options - Configuration options
	 * @param {string} [options.containerSelectorId='#field-add-validation-config-react-container'] - jQuery selector for the container
	 * @param {string[]} [options.supportedFieldTypes=[]] - List of field types that support validation
	 * @param {jQuery} options.parentElement - Parent jQuery element containing the container
	 * @param {Object} [options.customFieldTypeMap={}] - Map of field type codes to field type names
	 * @param {Object} [options.customValidationPlaceholders={}] - Placeholders available for validation expressions
	 * @param {number} [options.maxFieldLimitWithValidation=0] - Maximum number of fields that can have validation enabled
	 * @param {Object[]} [options.fields=[]] - Array of field objects to count existing validations
	 * @param {string} [options.placeholderAnchorSelector] - Selector for the element to anchor validation placeholder dropdown
	 */
	window.FieldValidationService = function(options) {
		this.containerSelectorId = options.containerSelectorId || '#field-add-validation-config-react-container';
		this.supportedFieldTypes = options.supportedFieldTypes || [];
		this.parentElement = options.parentElement;
		this.customFieldTypeMap = options.customFieldTypeMap || {};
		this.currentWorkspaceId = window.currentWorkspace && window.currentWorkspace.id;
		this.customValidationPlaceholders = PlaceholdersParserUtil.convertPlaceholdersToHash(options.customValidationPlaceholders || {});
		this.maxFieldLimitWithValidation = options.maxFieldLimitWithValidation || 0;
		this.fields = options.fields || [];
		this.moduleName =  options.moduleName || '';
		this.moduleId = options.moduleId || '';
		this.corruptedFields = options.corruptedFields || [];
		this.placeholderAnchorSelector = options.placeholderAnchorSelector;
		// count number of fields with validation enabled
		this.noOfFieldsWithValidationEnabled = this.fields.filter(field => field.field_options && field.field_options.validation_type).length;
		this.disableToggleTooltip = I18n.t("js_translations.custom_fields.max_validation_limit_reached",{ limit: this.maxFieldLimitWithValidation });
		this.dateFieldTypes = ["custom_date_time", "custom_date", "custom_date_time_split"];
		this.unsupportedRegexValidationFields = ["custom_checkbox", "custom_date_time", "custom_date", "custom_date_time_split"];
		this.placeholdersFieldTypeMapping = options.placeholdersFieldTypeMapping || {};
	}

	FieldValidationService.prototype = {
		/**
		 * Checks if a field type supports validation configuration.
		 * 
		 * @param {Object} field - The field object to check
		 * @param {string} field.type - The field type code
		 * @returns {boolean} True if the field type supports validation
		 */
		isSupported: function(field) {
			var isFormulaField = field.field_options && field.field_options.formula === "true";
			var isValidationUnsupportedSharedField = this.unsupportedRegexValidationFields.includes(this.customFieldTypeMap[field.type]) && field.derived;
			return this.supportedFieldTypes.includes(this.customFieldTypeMap[field.type]) && !isFormulaField && !isValidationUnsupportedSharedField;
		},

		/**
		 * Gets the placeholder name for the current field to be used in validation expressions.
		 * For existing fields, removes the account_id suffix from the field name.
		 * For new fields, returns 'current_field'.
		 * 
		 * @param {Object} field - The field object
		 * @param {number} [field.id] - The field ID (undefined for new fields)
		 * @param {string} field.name - The field name
		 * @param {number} field.account_id - The account ID
		 * @returns {string} The placeholder name for use in expressions
		 */
		getCurrentFieldPlaceholderName: function(field) {
			if(field.id) {
				// remove accountId from the field name
				return field.name.replace(`_${field.account_id}`, '');
			} else {
				return 'current_field';
			}
		},

		/**
		 * Gets the validation config container jQuery element.
		 * 
		 * @returns {jQuery|null} The container element or null if not found
		 */
		getContainer: function() {
			var container = this.parentElement.find(this.containerSelectorId);
			return container.length ? container : null;
		},

		/**
		 * Initializes the validation config container for a field.
		 * Stores field options in container data and shows/hides based on field support.
		 * 
		 * @param {Object} field - The field object
		 * @param {Object} field.field_options - The field's options containing validation config
		 */
		initContainer: function(field) {
			var validationConfigContainer = this.getContainer();
			if(validationConfigContainer) {
				validationConfigContainer.data('fieldValidationOptions', field.field_options);
				if(this.isSupported(field)) {
					this.showContainer(field);
					this.revalidateIfCorrupted(field);
				} else {
					this.hideContainer();
				}
			}
		},

		/**
		 * Shows the validation config container and initializes the React MFE with field data.
		 * Sends INIT_STATE message to React component with current validation configuration.
		 * 
		 * @param {Object} field - The field object
		 * @param {Object} field.field_options - The field's options
		 * @param {string} [field.field_options.validation_type] - Type of validation ('regex' or 'expression')
		 * @param {string} [field.field_options.validation_constraint] - The validation rule/pattern
		 * @param {string} [field.field_options.validation_error_message] - Error message to display on validation failure
		 */
		showContainer: function(field) {
			var validationConfigContainer = this.getContainer();
			var isSharedField = field.derived;
			var isRegexValidationUnsupported = this.unsupportedRegexValidationFields.includes(this.customFieldTypeMap[field.type]);
			var testExpressionFieldTypeMapping = Object.assign({}, this.placeholdersFieldTypeMapping, { [this.getCurrentFieldPlaceholderName(field)]: this.customFieldTypeMap[field.type] });
			if(validationConfigContainer) {
				this.postMessageToReactMfe({
					type: 'INIT_STATE',
					response: {
						placeholderAnchorSelector: this.placeholderAnchorSelector,
						validationType: field.field_options.validation_type,
						validationConstraint: field.field_options.validation_constraint,
						validationErrorMessage: field.field_options.validation_error_message,
						currentFieldPlaceholderName: this.getCurrentFieldPlaceholderName(field),
						placeholders: this.customValidationPlaceholders,
						disabled: field.field_options.archived === 'true' || isSharedField, // disable if field is archived or shared
						disableToggle: this.noOfFieldsWithValidationEnabled >= this.maxFieldLimitWithValidation,
						disableToggleTooltipMsg: this.disableToggleTooltip,
						validationTypeOptions: (isSharedField || isRegexValidationUnsupported) ? []: null,
						defaultValidationType: isRegexValidationUnsupported ? 'custom' : 'regex',
						testExpressionFieldTypeMapping: testExpressionFieldTypeMapping
					}
				});
				validationConfigContainer.show();
			}
		},

		/**
		 * Hides the validation config container.
		 */
		hideContainer: function() {
			var validationConfigContainer = this.getContainer();
			if(validationConfigContainer) {
				this.postMessageToReactMfe({
					type: 'INIT_STATE',
					response: {
						validationType: null,
						validationConstraint: null,
						validationErrorMessage: null,
					}
				});
				validationConfigContainer.hide();
			}
		},

		/**
		 * validates the field if it has a corrupted placeholder.
		 * @param {*} field - The field object to validate
		 */
		revalidateIfCorrupted: function(field) {
			if(this.corruptedFields.includes(field.name)) {
				var validationConfigContainer = this.getContainer();
				validationConfigContainer.addClass('disabled');
				this.validateConfig(field, this.moduleName, this.moduleId)
				.catch(function() {
					// ignore the error sent to mfe
				}).finally(function() {
					validationConfigContainer.removeClass('disabled');
				})
			}
		},

		/**
		 * Updates the field object with current validation options from the React MFE.
		 * Only updates if the field type supports validation and container exists.
		 * 
		 * @param {Object} field - The field object to update
		 * @param {Object} field.field_options - The field's options object to be modified
		 */
		updateFieldOptions: function(field) {
			var validationConfigContainer = this.getContainer();
			var canAddFieldValidationConfig = this.isSupported(field);
			if(canAddFieldValidationConfig && validationConfigContainer) {
				var { validation_type, validation_constraint, validation_error_message } = this.getFieldValidationOptions();
				var currentFieldOptions = field.field_options || {};
				var isModified = ( validation_type !== currentFieldOptions.validation_type
					|| validation_constraint !== currentFieldOptions.validation_constraint
					|| validation_error_message !== currentFieldOptions.validation_error_message);
				Object.assign(field.field_options, { validation_type, validation_constraint, validation_error_message });
				if(field.id && isModified) {
					// for audit log
					field.modified = true;
				}
				this.updateFieldValidationCount(validation_type);
			}
		},

		/**
		 * Updates the count of fields with validation enabled.
		 * Increments if validation is enabled, decrements if disabled.
		 * 
		 * @param {string|null} validationType - The validation type or null/undefined if disabled
		 */
		updateFieldValidationCount: function(validationType) {
			validationType ? this.noOfFieldsWithValidationEnabled++ : this.noOfFieldsWithValidationEnabled--;
		},

		/**
		 * Gets the current field validation options stored in the container's data.
		 * 
		 * @returns {Object} The field validation options object with validation_type, 
		 *                   validation_constraint, and validation_error_message properties
		 */
		getFieldValidationOptions: function() {
			var validationConfigContainer = this.getContainer();
			var fieldValidationOptions = validationConfigContainer && validationConfigContainer.data('fieldValidationOptions');
			return fieldValidationOptions || {};
		},

		/**
		 * Dispatches a custom event to communicate with the React MFE component.
		 * 
		 * @param {Object} payload - The message payload to send
		 * @param {string} payload.type - Message type ('INIT_STATE' or 'UPDATE_ERRORS')
		 * @param {Object} payload.response - The response data for the message
		 */
		postMessageToReactMfe: function(payload) {
			window.dispatchEvent(new CustomEvent('fs-react-mfe-post-message', { detail: {
				selector: this.containerSelectorId,
				actionName: 'fieldValidationConfig',
				data: payload
			}}));
		},

		/**
		 * Validates the field's validation configuration by calling the backend API.
		 * Performs client-side required field checks before making the API call.
		 * 
		 * @param {Object} field - The field object being validated
		 * @param {string} moduleName - The module name for expression context (e.g., 'service_catalog')
		 * @param {number|string} moduleId - The module ID for expression context
		 * @returns {Promise<void>} Resolves if validation passes, rejects with error response if fails
		 * @throws {string} Rejects with 'validation_constraint is required' if constraint is empty
		 * @throws {string} Rejects with 'validation_error_message is required' if error message is empty
		 * @throws {Object} Rejects with API error response object on server validation failure
		 */
		validateConfig: function(field, moduleName, moduleId) {
			var url = API_V2_PATH + '/ws/' + this.currentWorkspaceId + '/expression-evaluation/validate';
			var fieldValidationOptions = this.getFieldValidationOptions();
			var isRegexValidation = fieldValidationOptions.validation_type === 'regex';
			var requiredMsg = I18n.t('js_translations.validator.required');
			var maxLength = 255;
			var maxLengthMsg = I18n.t("js_translations.validation_messages.max_length", { maxlength: maxLength });

			if(!fieldValidationOptions.validation_type) {
				// no validation enabled so skip validate api
				return Promise.resolve();
			}


			var sendError = (errors) => {
				this.postMessageToReactMfe({ type: 'UPDATE_ERRORS', response: { errors } });
			};

			let expr_data = {
				return_type: "boolean",
				expr: fieldValidationOptions.validation_constraint
			}

			var getValidationConstraintsErrorPayload = function(message, meta) {
				if(isRegexValidation) {
					return { pattern: { message }}
				}

				return { expression: { message, meta }}
			}

			// check required for validation_constraints
			if(!(fieldValidationOptions.validation_constraint && fieldValidationOptions.validation_constraint.trim())) {
				sendError(getValidationConstraintsErrorPayload(requiredMsg, { error_origin: 'internal' }));
				return Promise.reject('validation_constraint is required');
			}

			// check required for validation_error_message
			if(!(fieldValidationOptions.validation_error_message && fieldValidationOptions.validation_error_message.trim())) {
				sendError({ errorMessage: { message: requiredMsg }});
				return Promise.reject('validation_error_message is required');
			}

			// check max length (255 chars)
			if (fieldValidationOptions.validation_error_message.trim().length > maxLength) {
				sendError({ errorMessage: { message: maxLengthMsg }});
				return Promise.reject('validation_error_message max length');
 			}


			if(isRegexValidation) {
				// prefix the regexMatch for the regex type validation
				expr_data.expr = "regexMatch({{current_field}}, '" + fieldValidationOptions.validation_constraint + "')";
			}

			if(!isRegexValidation) {
				var fieldOptions = {};
				var isDateField = this.dateFieldTypes.includes(this.customFieldTypeMap[field.type]);
				var requireTimeInfoCheckbox = this.parentElement.find('input[name|="date_only"]');
				var isTimeInfoRequired  = requireTimeInfoCheckbox.length > 0 && requireTimeInfoCheckbox.prop("checked");
				if(isDateField && !isTimeInfoRequired) {
					// if time info is not required, then set the date_only to true
					fieldOptions.date_only = "true";
				}
				expr_data.options = {
					module_name: moduleName,
					module_id: moduleId,
					validate_field_name: this.getCurrentFieldPlaceholderName(field),
					validation_type: "hard",
					field_details: {
						name: this.getCurrentFieldPlaceholderName(field),
						type: this.customFieldTypeMap[field.type],
						options: fieldOptions
					}
				}
			}

			return new Promise(function (resolve, reject) {
				privateApiAjax({
					url: url,
					type: 'post',
					dataType: 'json',
					data: JSON.stringify(expr_data),
					success: function () {
						resolve();
					},
					error: function (data) {
						var err_response = JSON.parse(data.responseText);
						if(err_response.errors) {
							// send the first error to mfe
							sendError(getValidationConstraintsErrorPayload(err_response.errors[0].message, err_response.errors[0].meta));
						} else {
							// unknown errors
							toastr.error(I18n.t('js_translations.common.something_went_wrong'));
						}
						reject(err_response);
					}
				});
			})
		}
	}
})(jQuery);

var expressionValidationUtil = (function($) {
	var defaultFieldElementResolver = function(error) {
		var meta = error.meta;
		var fieldName = meta && meta.field_name || error.field;
		return fieldName && $(`[data-field-name="${fieldName}"]`);
	}

	var renderInlineError =  function({
		errors,
		validator,
		resolveFieldElement
	}) {
		if(!validator) return;

		errors.forEach(function(error){
			var fieldElement = typeof resolveFieldElement === 'function' ? resolveFieldElement(error) : defaultFieldElementResolver(error);
			if(fieldElement && fieldElement.length > 0) {
				// When more than one elements returns (e.g. date + time, share the same data-field-name),
				// narrow down to the primary validatable input
				if(fieldElement.length > 1) {
					// filter non hidden elements
					fieldElement = fieldElement.filter(':not([type="hidden"])').first();
				}
				fieldElement.data("field-inline-server-error", error.message);
				// add the class to activate the server-errors rule, to prevent form submit
				fieldElement.addClass("field-inline-server-error");
				validator.element(fieldElement);
			}
		});
	}


	var tryHandleInlineFieldErrors = function(errors, errorHandlerFn) {
		var serverInlineErrors = errors ? errors.filter(function(err) { return err.meta && err.meta.type === 'inline'})  : [];
		if(serverInlineErrors.length) {
			errorHandlerFn(serverInlineErrors);
			return true;
		}

		return false;
	}

	var getFieldsDependencyMapping = function(fields, resolveFieldNameSelector) {
		var placeholderDependencyMapping = {};
		fields.forEach(function(field) {
			var placeholdersList = field.field_options && field.field_options.validation_expr && field.field_options.validation_expr.placeholders || [];
			placeholdersList.forEach(function(placeholderKey) {
				placeholderDependencyMapping[placeholderKey] = placeholderDependencyMapping[placeholderKey] || [];
				var fieldNameSelector = field.name;
				if(typeof resolveFieldNameSelector === 'function') {
					fieldNameSelector = resolveFieldNameSelector(field);
				}
				placeholderDependencyMapping[placeholderKey].push(fieldNameSelector);
			});
		});

		return placeholderDependencyMapping;
	}

	var getSIDependentFields = function(targetElement) {
		var targetField = (targetElement.data('field-name') || '').split('~');
		var itemId = targetField[0];
		var fieldName = targetField[1];
		var itemDependentFieldsMap = this.fieldValidationDependencyMap[itemId];
		return itemDependentFieldsMap && fieldName ? itemDependentFieldsMap[fieldName] : [];
	}

	var registerFormChangeEvent =  function($formElement, getDependentFields) {
		var _changeHandler = function(event) {
			var targetElement = jQuery(event.target);
			if(targetElement.length > 0) {
				var validator = targetElement.closest('form').data('validator');
				if(!validator) {
					return;
				}
				if (targetElement.hasClass('field-inline-server-error')) {
					// remove the field inline server error class
					targetElement.removeClass('field-inline-server-error');
					// validate the target field
					validator.element(targetElement);
				}
	
				// check for dependent fields and reset error for them
				if(typeof getDependentFields === 'function') {
					var dependentFields = getDependentFields(targetElement) || [];
					dependentFields.forEach(function(fieldNameSelector) {
						var fieldElement = $(fieldNameSelector);
						if(fieldElement && fieldElement.length > 0 && fieldElement.hasClass('field-inline-server-error')) {
							fieldElement.removeClass('field-inline-server-error');
							validator.element(fieldElement);
						}
					});
				}
			}
		}

		// NOTE: for PORTAL_V2: multiselect-lookup change event not captured, if needed, fix to handle in power-select component. 
		$formElement.off('change.expressionValidationUtil').on('change.expressionValidationUtil', _changeHandler);
	}

	var handleSiInlineErrors = function(options) {
		var self = this;
		var hasInlineErrors = this.tryHandleInlineFieldErrors(options.errors, function(fieldValidationErrors) {
			if(options.closeSideModal) {
				$('#side-modal-close').trigger('click');
			}
			self.renderInlineError({
				errors: fieldValidationErrors,
				validator: options.formElement.data("validator"),
				resolveFieldElement: function(error) {
					var meta = error.meta
					var itemId = meta && meta.item_id || options.catalogId;
					var fieldName = meta && meta.field_name || error.field;
					return $(options.formElementSelector(fieldName, itemId));
				}
			});
		});

		return hasInlineErrors;;
	}

	return {
		tryHandleInlineFieldErrors: tryHandleInlineFieldErrors,
		renderInlineError: renderInlineError,
		getFieldsDependencyMapping: getFieldsDependencyMapping,
		registerFormChangeEvent: registerFormChangeEvent,
		getSIDependentFields: getSIDependentFields,
		handleSiInlineErrors: handleSiInlineErrors
	}
})(jQuery);

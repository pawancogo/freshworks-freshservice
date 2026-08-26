var ExpressionDialogService = (function ($) {
	var methods = {};

	methods.addPlaceholderInExpTestParams = function (inputText, parent, node_type) {
		var $test_body = parent.find('#test-params tbody'), test_value = '', placeholder = '',
			formData = parent.serializeObject(), requestUrl;
		FilterMethods.formatTestParamData(formData);
		test_params = formData['test_params'] || {};
		function onSuccessPlaceholder(res) {
			if (res && res.placeholders !== undefined) {
				$test_body.empty();
				jQuery.each(res.placeholders.uniq(), function (_index, expr) {
					placeholder = test_params && test_params['{{' + expr + '}}'];
					test_value = placeholder ? placeholder : '';
					$test_body.append('<tr>' +
						'<td title="{{' + expr + '}}" class="tooltip"><input type="text" name="test_key" class="test_specific_key" disabled value=\'{{' + expr + '}}\'></td>' +
						'<td><input type="text" name="test_value" class="test_specific_value" placeholder=' + I18n.t('js_translations.enter') + ' autocomplete="off" value="' + test_value + '"></td>' +
						'</tr>');
				});
				if ($test_body.find('tr').length) {
						parent.find('.test-exp-btn').addClass('test-exp-new-btn');
						if (parent.find('#test-params').hasClass('hide'))
							parent.find('#test-params').removeClass('hide');
						parent.find('#test-exp-wrap').show();
				} else {
					parent.find('.test-exp-btn').removeClass('test-exp-new-btn');
					if (!parent.find('#test-params').hasClass('hide'))
						parent.find('#test-params').addClass('hide');
				}
			}
		}

		var PLACEHOLDER_REGEX = /{{([^}}]+)}/g;
		var placeholderArray = [], curMatch;
		while (curMatch = PLACEHOLDER_REGEX.exec(inputText)) {
			placeholderArray.push(curMatch[1]);
		}
		onSuccessPlaceholder({ placeholders: placeholderArray });
	};

	/**
	 * Formats test parameter data for expression evaluation
	 * Handles loop counter unwrapping and removes unnecessary fields
	 * @param {Object} form_json - The form data object to format
	 */
	methods.formatExpressionTestParamData = function (form_json) {
		var params = {};
		jQuery('.expression-builder-modal #test-params').find('tbody tr').each(function (index, element) {
			var el = jQuery(element);
			var key = el.find('.test_specific_key').val();

			params[key] = el.find('.test_specific_value').val();
		});
		form_json['operand_values'] = params;
		delete form_json.authenticity_token;
	}

	/**
	 * Tests/evaluates a builder expression with provided test parameters
	 * @param {string} node_type - The type of node being tested
	 * @param {jQuery} $testBtn - The test button jQuery element
	 */
	methods.testExppression = function (node_type, $testBtn) {
		var expr_form = jQuery('.ui-dialog-form');

		if (expr_form.valid()) {
			var formData = expr_form.serializeObject(),
				test_error_result = expr_form.find('.test-expr-error-result'),
				$expLoader = jQuery('#test-exp-loader'),
				output_type = expr_form.find('select[name="output_type"]').val();
			methods.formatExpressionTestParamData(formData);
			if (formData.exp_body.length == 0) {
				$('.expr-content .mentiony-popover').after('<label class="exp-body-error error">' + translate.get('required_message') + '</label>');
				return false;
			}
			
			var expr_data = {
				expr: formData.exp_body,
				return_type: output_type,
				operand_values: formData.operand_values,
			}

			$expLoader.removeClass('hide');
			jQuery('#place-dialog .x_close').trigger('click');
			$testBtn.addClass('disabled');
			var url = API_V2_PATH + '/ws/' + exprBuilderModal.workspace_data.current + '/expression-evaluation/evaluate';
			privateApiAjax({
				url: url,
				type: 'post',
				dataType: 'json',
				data: JSON.stringify(expr_data),
				success: function (res) {
					var expr_error_result = expr_form.find('.test-expr-error-result');
					if (!expr_error_result.hasClass('hide')) {
						expr_error_result.addClass('hide')
					}
					jQuery('.expression-builder-modal').addClass('expand has-test-results');
					expr_form.find('.test-results-pane').removeClass('hide');
					expr_form.find('.test-expr-result .result-label').text(formData.customlabel);
					expr_form.find('.test-expr-result .result_value').val(res.result);
					jQuery('.test-results-pane').show();

				},
				error: function (data) {
					var err_response = JSON.parse(data.responseText);
					expr_form.find('.test-expr-result .result_value').val('');
					test_error_result.removeClass('hide');
					err_response.errors ? test_error_result.find('.error_message').text(I18n.t('js_translations.wf_expression.error_codes.error_'+err_response.errors[0].code)) : toastr.error(I18n.t('js_translations.common.something_went_wrong'));
				},
				complete: function () {
					$testBtn.removeClass('disabled');
					$expLoader.addClass('hide');
				}
			});
		}
	}

	/**
	 * Validates a builder expression without test parameters
	 * @param {Function} successCallback - Callback to execute on successful validation
	 * @param {jQuery} saveBtn - The save button jQuery element
	 */
	methods.validateBuilderExpression = function (successCallback, saveBtn) {
		var expr_form = jQuery('.ui-dialog-form');

		if (expr_form.valid()) {
			var formData = expr_form.serializeObject(),
				test_error_result = expr_form.find('.test-expr-error-result'), 
				output_type = expr_form.find('select[name="output_type"]').val();

				if (formData.exp_body.length == 0) {
					$('.expr-content .mentiony-popover').after('<label class="exp-body-error error">' + translate.get('required_message') + '</label>');
					return false;
				}
		
			var expr_data = {
				expr: formData.exp_body,
				return_type: output_type
			}

			jQuery('#place-dialog .x_close').trigger('click');
			saveBtn.addClass('disabled');
			var url = API_V2_PATH + '/ws/' + exprBuilderModal.workspace_data.current + '/expression-evaluation/validate';
			privateApiAjax({
				url: url,
				type: 'post',
				dataType: 'json',
				data: JSON.stringify(expr_data),
				success: function (res) {
					if (res.success) {
						test_error_result.addClass('hide');

						if (typeof successCallback === 'function') {
							successCallback();
						}
					}
				},
				error: function (data) {
					var err_response = JSON.parse(data.responseText);
					test_error_result.removeClass('hide');
					err_response.errors ? test_error_result.find('.error_message').text(I18n.t('js_translations.wf_expression.error_codes.error_'+err_response.errors[0].code)) : toastr.error(I18n.t('js_translations.common.something_went_wrong'));
				},
				complete: function () {
					saveBtn.removeClass('disabled');
				}
			});
		}
	}

	return methods;
})(jQuery);


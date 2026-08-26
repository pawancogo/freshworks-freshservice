(function ($) {
  var LOOKUP_DATA_SOURCE = {
    LOCATION: '1'
  };

  /**
   * FormulaFieldWrapper
   * Attach to a *single formula output control* (text/number/checkbox/date/datetime).
   *
   * Responsibilities:
   * - Enforce read-only/disabled for formula output
   * - Append hint/help text (aria-describedby)
   * - Evaluate expr via expression-evaluation API
   * - Bind operand listeners (one wrapper => its own listeners)
   *
   * Usage (from PortalFormBuilder):
   *   $(outputControl).formulaFieldWrapper({
   *     fieldConfig: feed_json,
   *     container: this.container,   // jQuery element
   *     parent: parent_div,          // parent wrapper node
   *     formulaContext: { workspaceId, otherEntitySources: { item: {...} } }
   *   });
   */
  $.fn.formulaFieldWrapper = function (options) {
    var settings = $.extend({
      fieldConfig: null,
      container: null,
      parent: null,
      formulaContext: {},
      debounceMs: 500
    }, options);
    
    var formId = settings.formulaContext.formId;
    var getSelector = settings.formulaContext.getSelector;
    var formulaBulkEvaluator = settings.formulaContext.formulaBulkEvaluator;
    var evaluateAllFormulasOnLoad = settings.formulaContext.evaluateAllFormulasOnLoad || false;
    var $container = settings.container;
    var $parent = settings.parent;
    var fieldConfig = settings.fieldConfig;
    
    var details = fieldConfig.field_options.expression_details;
    var expr = details.ui_expr;
    var formFields = details.form_fields || [];
    var otherEntityFields = details.other_entity_fields.item || []; // Non form field entities
    var operands = Array.from(new Set([].concat(formFields, otherEntityFields)));
    var workspaceId = window.portal && window.portal.workspace_data.primary_ws_id
    var otherEntitySources = settings.formulaContext.otherEntitySources || {};
    var returnType = getReturnTypeForField(fieldConfig);
    var namespace = '.formulaWrapper';

    function isEmptyValue(val) {
      return val === null || val === undefined || val === '' ||
        (Array.isArray(val) && val.length === 0);
    }

    function isPowerSelectControl($el) {
      return !!($el.attr('data-power-select-id') !== undefined);
    }

    function getReturnTypeForField(fieldConfig) {
      var TYPE_TO_RETURN_TYPE = {
        custom_text: 'text',
        custom_decimal: 'decimal',
        custom_big_number: 'number',
        custom_checkbox: 'boolean',
        custom_date_time: 'date_time'
      };

      // TODO: This mapping currently handles only for SR Module. Other modules
      // (e.g., ticket, change, problem) may use 'date' and 'date_time' as direct field types 
      // Extend TYPE_TO_RETURN_TYPE when formula fields date fields are supported in those modules.
      var returnType = TYPE_TO_RETURN_TYPE[fieldConfig.type] || 'text';
      return (returnType === 'date_time' && fieldConfig.field_options && fieldConfig.field_options.date_only === 'true') ? 'date' : returnType;
    }

    function setFormulaFieldValue($outputControl, fieldConfig, result) {
      var type = fieldConfig.type;
      if (type === 'custom_checkbox') {
        $outputControl.prop('checked', !!result);
      } else if (type === 'custom_date' || type === 'custom_date_time') {
        var parsed = DateUtils.parseIsoToUserTimezoneDateTime(result);
        $outputControl.val(parsed.date || '');
        var $time = $outputControl.closest('.date-time-box').find('.datetimepair.time');
        if ($time && $time.length) {
          $time.val(parsed.time || '');
          // The a11y TimePicker UI (powerselect) listens to the hidden input's `onchange`
          // to rebuild and reflect the new time value.
          $time.trigger('change');
        }
      } else {  
        $outputControl.val(isEmptyValue(result) ? '' : String(result));
      }

      $outputControl.trigger('change');
    }

    function parseDateInputToIso($dateInput, $timeInput) {
      var date = Date.parseExact($dateInput.val(), DateUtils.DATE_PARSE_STRING);
      var dateStr = date ? date.toString('yyyy-MM-dd') : '';

      if ($timeInput && $timeInput.length) {
        return DateUtils.convertDateToIsoFormat(dateStr, $timeInput.val(), { appendZuluForUtc: true });
      }

      return dateStr;
    }

    function appendHintText($parent, fieldConfig, $control) {
      var helpText = fieldConfig.field_options.help_text;
      if (!helpText) return;

      var hintId = 'formula-help-text-' + fieldConfig.id;
      var safeHelpText = DOMPurify.sanitize(unescapeHtml(helpText), { ALLOWED_TAGS: [], ALLOWED_ATTR: [] });
      var $hint = $('<div />')
        .addClass('formula-hint-label-text')
        .attr('id', hintId)
        .text(safeHelpText);
      $parent.append($hint);

      if ($control && $control.length) {
        var describedBy = $control.attr('aria-describedby');
        $control.attr('aria-describedby', describedBy ? (describedBy + ' ' + hintId) : hintId);
      }
    }

    function readOperandValue(name, $container) {
      var selector = getSelector(name, formId);
      var $control = $container.find(selector);

      if ($control.is('input.hasDatePicker.date')) {
        var $dateInput = $control.filter('input.hasDatePicker.date').first();
        var $box = $dateInput.closest('.date-time-box');
        var $timeInput = $box.find('input.datetimepair.time').first();
        return parseDateInputToIso($dateInput, $timeInput);
      }

      if ($control.is('input[type="checkbox"]')) {
        return $control.prop('checked');
      }

      if (isPowerSelectControl($control)) {
        var v = $control.powerselect('value');
        if (Array.isArray(v)) {
          // For formulas, multi-select values should be treated as display text.Normalize to a comma-separated string
          if ($control.is('select')) {
            var displayVals = v.map(function (x) {
              // Try to resolve id -> option text from the underlying <select>
              var $opt = $control.find('option[value="' + String(x) + '"]').first();
              return ($opt && $opt.length) ? $opt.text() : '';
            }).filter(function (s) { return !isEmptyValue(s); });
            if (displayVals.length) return displayVals.join(', ');
          }

          // For multi-lookup, `valueList()` holds display text.
          var valueList = $control.powerselect('valueList');
          if (Array.isArray(valueList) && valueList.length) {
            return valueList.join(', ');
          }
        }
        if (v && typeof v === 'object') {
          // Location lookup store user-facing label in `text`, hence handling it separately
          var fieldOpts = $control.data('fieldOptions');
          if (fieldOpts) {
            fieldOpts = (typeof fieldOpts === 'string') ? JSON.parse(fieldOpts) : fieldOpts;
            if (fieldOpts.field_options && fieldOpts.field_options.data_source === LOOKUP_DATA_SOURCE.LOCATION) {
              return v.text;
            }
          }

          if (v.val !== undefined) return v.val;
        }
        return v;
      }

      return $control.val();
    }

    // Build operand values for a formula
    function buildOperandValuesForFormula(formula, operandValues) {
      formula.operands.forEach(function (op) {
        if (formula.otherEntityFields && formula.otherEntityFields.indexOf(op) !== -1) {
          operandValues[op] = otherEntitySources[op] ? otherEntitySources[op] : null;
          return;
        }
        operandValues[op] = readOperandValue(op, $container);
      });
    }

    function shouldEvaluateFormulaOnLoad(formFields) {
      // static-only, item-only, static+item
      if (!formFields.length) return true;

      // prepopulation case: check all the form fields have value
      return formFields.every(function (op) {
        return !isEmptyValue(readOperandValue(op, $container));
      });
    }

    function queueBulkEvaluation(formulas) {
      if (!formulas || !formulas.length) return;

      formulas.forEach(function (f) {
        formulaBulkEvaluator._bulkEvalCache[f.id] = f;
      });

      if (formulaBulkEvaluator._bulkEvalDebounceTimer) {
        clearTimeout(formulaBulkEvaluator._bulkEvalDebounceTimer);
      }

      formulaBulkEvaluator._bulkEvalDebounceTimer = setTimeout(function () {
        var formulasToEvaluate = Object.values(formulaBulkEvaluator._bulkEvalCache || {});
        formulaBulkEvaluator._bulkEvalCache = {};
        formulaBulkEvaluator._bulkEvalDebounceTimer = null;

        if (!formulasToEvaluate.length) return;

        evaluateFormula(formulasToEvaluate);
      }, settings.debounceMs);
    }

    function evaluateInitial() {
      // NOTE: `evaluateInitial()` is invoked once per formula-field wrapper on load.
      // Since all wrappers share the same evaluator instance, debounce *globally*.
      var formulas = evaluateAllFormulasOnLoad ? formulaBulkEvaluator.getAllFormulas() : formulaBulkEvaluator.getOnLoadFormulas();
      queueBulkEvaluation(formulas || []);
    }


    function evaluateBulk(formulas, operandValues) {
      var bulkEvaluateTask = function () {
        return performServerCall({
          url: API_V2_PATH + '/ws/' + workspaceId + '/expression-evaluation/bulk_evaluate?suppress_errors=true',
          type: 'POST',
          dataType: 'json',
          data: JSON.stringify({ formulas: formulas, operand_values: operandValues || {} }),
          headers: { 'Content-Type': 'application/json' }
        }, true);
      };

  
      if (!portalUtils._bulkEvaluateReqLimitter) {
        portalUtils._bulkEvaluateReqLimitter = new Concurrently(3);
      }
      return portalUtils._bulkEvaluateReqLimitter.pushTask(bulkEvaluateTask);
    }

    function evaluateFormula(formulas) {
      var requestEntries = [];
      var formulasPayload = [];
      var operandValues = {};

      formulas.forEach(function (f) {
        buildOperandValuesForFormula(f, operandValues);

        // If form-dependent but no controlling value, no need to evaluate
        if (f.formFields.length) {
          var hasEmptyOperand = f.formFields.some(function (op) { return isEmptyValue(operandValues[op]); });
          if (hasEmptyOperand) {
            setFormulaFieldValue(f.$outputControl, f.fieldConfig, '');
            return;
          }
        }

        requestEntries.push(f);
        formulasPayload.push({
          expr: f.expr,
          return_type: f.returnType
        });
      });

      if (formulasPayload.length) {
        evaluateBulk(formulasPayload, operandValues)
          .then(function (resp) {
            var results = resp.results;
            if (!results || !results.length) return;

            requestEntries.forEach(function (formula, i) {
              var resultValue = results[i].result;
              setFormulaFieldValue(formula.$outputControl, formula.fieldConfig, resultValue);
            });
          })
          .catch(function () { });
      }
    }

    return this.each(function () {
      var $outputControl = $(this);

      // Ensure read-only/disabled semantics
      $outputControl.attr('aria-disabled', true);
      $outputControl.attr('readonly', true);
      $outputControl.closest('.custom-field').addClass('disabled-field-group');

      // Mark as formula field - values will be filtered out during form submission
      $outputControl.attr('data-formula', 'true');

      // Handle checkbox/date/date-time formula outputs like portal_sr_executor disable logic
      if (fieldConfig.type === 'custom_checkbox') {
        $outputControl.attr('tabindex', -1);
        $outputControl.closest('.custom-field').css('pointer-events', 'none');
      }

      if (fieldConfig.type === 'custom_date' || fieldConfig.type === 'custom_date_time') {
        var $dateNode = $outputControl;
        $dateNode.attr('tabindex', -1);
        $dateNode.parent().siblings('.btn-clear').hide();

        var $box = $dateNode.closest('.date-time-box');
        var $timeNode = $box.find('input.datetimepair.time').first();//Date-time field's time input
        if ($timeNode && $timeNode.length) {
          $timeNode.prop('readOnly', true);
          $timeNode.attr('tabindex', -1);
          $timeNode.attr('data-formula', 'true');
        }
        
        var $supportTimeNode = $box.find('input.support-time').first();//dates only field's hidden time input
        if ($supportTimeNode && $supportTimeNode.length) {
          $supportTimeNode.attr('data-formula', 'true');
        }
      }

      // Append hint text to the output control
      appendHintText($parent, fieldConfig, $outputControl);

      var formulaEntry = {
        id: fieldConfig.id,
        fieldConfig: fieldConfig,
        $outputControl: $outputControl,
        expr: expr,
        returnType: returnType,
        operands: operands,
        formFields: formFields,
        otherEntityFields: otherEntityFields,
        shouldEvaluateFormulaOnLoad: shouldEvaluateFormulaOnLoad(formFields)
      };

      formulaBulkEvaluator.registerFormula(formulaEntry);
      // Bind operand listeners (per-formula-field wrapper)
      formFields.forEach(function (name) {
        var selector = getSelector(name, formId);
        var events = 'change' + namespace + ' formulaOperandUpdated' + namespace;
        $container.off(events, selector);
        $container.on(events, selector, function () { 
          queueBulkEvaluation(formulaBulkEvaluator.getFormulasForOperand(name) || []); });
      });

      if (evaluateAllFormulasOnLoad || formulaEntry.shouldEvaluateFormulaOnLoad) {
        evaluateInitial();
      }
    });
  };
})(jQuery);



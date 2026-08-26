(function ($) {
  
  portalUtils.FORMULA_OTHER_ENTITY_SOURCE_MAPPING = {
    SR: {
      name: 'name',
      category_name: 'category.name',
      cost: 'cost',
      quantity: 'quantity',
      short_description: 'short_description',
      delivery_time: 'delivery_time'
    }
  };

  function readValueAtPath(sourceObj, pathStr) {
    if (!sourceObj || !pathStr) return null;

    var dottedPath = String(pathStr);
    if (dottedPath.indexOf('.') === -1) {
      return (sourceObj[dottedPath] === undefined) ? null : sourceObj[dottedPath];
    }

    var segments = dottedPath.split('.');
    var target = sourceObj;
    for (var i = 0; i < segments.length; i++) {
      if (target === null || target === undefined) return null;
      target = target[segments[i]];
    }
    return (target === undefined) ? null : target;
  }

  /**
   * Builds `otherEntitySources` by iterating a mapping and reading values from sources.
   *
   * Example:
   *   portalUtils.buildOtherEntitySourcesFromMapping(
   *     { item: serviceData },
   *     portalUtils.FORMULA_OTHER_ENTITY_SOURCE_MAPPING
   *   )
   */

  portalUtils.buildOtherEntitySourcesFromMapping = function (sourceData = {}, sourceMapping = {}) {
    var out = {};

    Object.keys(sourceMapping).forEach(function (entityKey) {
      out[entityKey] = readValueAtPath(sourceData, sourceMapping[entityKey]);
    });

    return out;
  };

  portalUtils.buildFormulaFieldContext = function (formId, data, options = {}) {
    return {
      formId: formId,
      getSelector: options.getSelector || '',
      otherEntitySources: portalUtils.buildOtherEntitySourcesFromMapping(
        data,
        portalUtils.FORMULA_OTHER_ENTITY_SOURCE_MAPPING[options.module]
      ),
      formulaBulkEvaluator: new portalUtils.FormulaBulkEvaluator(),
      evaluateAllFormulasOnLoad: options.evaluateAllFormulasOnLoad || false,
    };
  };
  /**
   * Binds listeners that trigger `formulaOperandUpdated` for the rendered field.
   *
   * Supported:
   * - `custom_date`, `custom_date_time` (date + time + clear button)
   * - Powerselect backed fields (change event on select/input node passed)
   *
   * @param {String} fieldType
   * @param {Object} opts
   * @param {jQuery} opts.dateTimeBox
   * @param {jQuery} opts.timeElement
   * @param {jQuery} opts.element
   */
  portalUtils.bindFormulaOperandUpdatedHandler = function (fieldType, opts) {
    var namespace = '.formulaOperandEvntWrapper';
    var options = opts || {};

    function triggerFormulaOperandUpdatedEvent($triggerEl) {
      $triggerEl.trigger('formulaOperandUpdated');
    }

    function bindFormulaOperandUpdatedEvent($el, eventName, $triggerElm) {
      eventName = eventName || 'change';
      if (!$el || !$el.length) return;
      $el.off(eventName + namespace).on(eventName + namespace, function () {
        triggerFormulaOperandUpdatedEvent($triggerElm || $el);
      });
    }

    if (fieldType === 'custom_date' || fieldType === 'custom_date_time') {
      var $dateTimeBox = options.dateTimeBox;
      var $timeElement = options.timeElement;

      if (!$dateTimeBox || !$timeElement) return;

      var $dateInputElement = $dateTimeBox
        .find('input.date.hasDatePicker, input.hasDatePicker.date, input.date')
        .first();

      bindFormulaOperandUpdatedEvent($dateInputElement);
      bindFormulaOperandUpdatedEvent($timeElement, 'change', $dateInputElement);
      bindFormulaOperandUpdatedEvent($dateTimeBox.find('.btn-clear'), 'click', $dateInputElement);

      return;
    }

    if(fieldType === 'custom_lookup_bigint') { 
      var $element = options.element;

      bindFormulaOperandUpdatedEvent($element.find('.lookup-field-clear'), 'click', $element.find('input.autocomplete-mask-element'));
    }
    var $element = options.element;
    if (!$element || !$element.length) return;

    bindFormulaOperandUpdatedEvent($element);
  };

  /**
   * FormulaBulkEvaluator
   *
   * - On formula field load: `registerFormula()` stores the formula entry in `formulaById`.
   * - On form load: `getOnLoadFormulas()` returns formulas that should evaluate on load.
   * - On operand change: `getFormulasForOperand()` returns formulas specific to the operand, updates
   *   `_bulkEvalCache`, and triggers a debounced bulk-evaluation API call.
   *
   * Note: Multiple operand changes within the debounce window update `_bulkEvalCache`, but only one
   * bulk API call is triggered. The bulk API uses `_bulkEvalCache` to build its payload, then clears
   * the cache after the debounce completes.
   */

  portalUtils.FormulaBulkEvaluator = function () {
    // operandApiName -> { formulaId: formulaEntry }
    this.formulaById = {};

    this._bulkEvalDebounceTimer = null;
    this._initialRecheckScheduled = false;
    // formulaId -> formulaEntry
    this._bulkEvalCache = {};

    this.registerFormula = function (formulaEntry) {
      this.formulaById[formulaEntry.id] = formulaEntry;
    };

    this.getAllFormulas = function () {
      return Object.values(this.formulaById || {});
    };
    
    this.getOnLoadFormulas = function () {
      return this.getAllFormulas().filter(function (f) { return !!f.shouldEvaluateFormulaOnLoad; });
    };

    this.getFormulasForOperand = function (operandApiName) {
      if (!operandApiName) return [];
      return this.getAllFormulas().filter(function (f) { return f.formFields && f.formFields.indexOf(operandApiName) !== -1; });
    };
  }
})(jQuery);



(function(global){
  var ApplicableToClients = {};

  function getOpt(options, key, defaultValue) {
    return options && options[key] !== undefined ? options[key] : defaultValue;
  }

  ApplicableToClients.init = function(options) {
    // Scope and selectors
    var $scope = jQuery(getOpt(options, 'scope', document));
    var modeSelector = getOpt(options, 'modeSelect', '#applicable-action-type-select');
    var clientsSelector = getOpt(options, 'clientsSelect', '#client-search-select');
    var specificSelector = getOpt(options, 'specificContainer', '#specific-clients-container');
    var confirmSelector = getOpt(options, 'confirmSelector', '#confirm-all-clients-checkbox');
    var submitBtn = getOpt(options, 'submitBtn', null);
    var dropdownParent = getOpt(options, 'dropdownParent', $scope);
    var initialData = getOpt(options, 'initialData', null);
    var placeholder = getOpt(options, 'placeholder', $scope.find(clientsSelector).data('placeholder'));
    var ajaxUrl = getOpt(options, 'ajaxUrl', '/search/autocomplete/workspaces');
    var confirmContainer = getOpt(options, 'confirmContainer', null);

    // jQuery elements
    var $mode = $scope.find(modeSelector);
    var $clients = $scope.find(clientsSelector);
    var $specific = $scope.find(specificSelector);
    var $confirm = confirmContainer ? $scope.find(confirmContainer) : jQuery();
    var $confirmCheckbox = $scope.find(confirmSelector);
    var $submit = submitBtn ? jQuery(submitBtn) : jQuery();
    var $ops = $scope.find('.operations-container');
    var $separator = $scope.find('.form-separator');

    // Only for Add/Remove Clients modals
    var isClientApplicabilityModal = $scope.find('.client-applicability-modal').length > 0;

    if ($mode.length && !$mode.data('select2')) {
      var modeSelect2Options = { minimumResultsForSearch: Infinity, dropdownParent: dropdownParent };
      if (isClientApplicabilityModal) {
        modeSelect2Options.dropdownCssClass = 'clients-select2-dropdown';
      }
      $mode.select2(modeSelect2Options);
    }

    if ($clients.length && !$clients.data('select2')) {
      var select2Options = {
        multiple: true,
        ajax: { url: ajaxUrl, dataType: 'json', delay: 250,
          data: function(params){ return { qf: 'name', q: params }; },
          results: function(data){ var clients = data.results || []; return { results: clients.map(function(c){ return { id: c.id, text: c.name, state: c.state }; }) }; }
        },
        allowClear: true, minimumInputLength: 2,
        escapeMarkup: function(m){ return jQuery('<div>').text(String(m)).html(); }, dropdownParent: dropdownParent
      };
      if (placeholder) select2Options.placeholder = placeholder;
      if (initialData) select2Options.initSelection = function(element, callback){ callback(initialData); };
      var defaultFormatSelection = function(client){
        if (!client.id) { return client.text; }
        var clientName = client.text;
        var isInactive = (client.state === 'inactive');
        if (isInactive) {
          var safeName = jQuery('<div>').text(clientName).html();
          return '<span>' + safeName + ' <i class="ficon-warning-circle tooltip" data-original-title="' + I18n.t('js_translations.client_deactivated') + '"></i></span>';
        }
        return clientName;
      };
      select2Options.formatSelection = getOpt(options, 'formatSelection', defaultFormatSelection);
      var defaultFormatResult = function(client){
        if (!client.id) { return client.text; }
        var clientName = client.text;
        if (client.state === 'inactive') { return clientName + ' (' + I18n.t('js_translations.deactivation.deactivated') + ')'; }
        return clientName;
      };
      select2Options.formatResult = getOpt(options, 'formatResult', defaultFormatResult);
      $clients.select2(select2Options);
    }

    var getSelectedClientIds = function(){
      var selected = $clients.val();
      if (Array.isArray(selected)) { return selected; }
      if (typeof selected === 'string') { return selected ? selected.split(',') : []; }
      return [];
    };

    var toggleSpecific = function(val){ $specific.toggleClass('hide', val !== 'specific_clients'); };

    var updateSubmitAndConfirm = function(val){
      var effectiveVal = $mode.length ? val : 'specific_clients';
      var selectedIds = getSelectedClientIds();
      var isAll = effectiveVal === 'all_clients';
      var isSpecific = effectiveVal === 'specific_clients';

      $confirm.toggleClass('hide', !isAll);

      var hideOps = isAll;
      $ops.toggleClass('hide', hideOps);

      // Separator should appear only for All clients mode
      $separator.toggleClass('hide', !isAll);
      if ($submit.length) {
        var canSubmit = (isAll && $confirmCheckbox.is(':checked')) || (isSpecific && selectedIds.length > 0);
        $submit.prop('disabled', !canSubmit).toggleClass('disabled', !canSubmit).attr('aria-disabled', !canSubmit);
      }
    };

    var api = {
      getMode: function(){ return $mode.val(); },
      setMode: function(v){ if ($mode.length) { $mode.select2('val', v).trigger('change'); } },
      clearClients: function(){ if ($clients.length) { $clients.val(null).trigger('change'); } },
      getSelectedClientIds: getSelectedClientIds
    };

    if ($mode.length) {
      toggleSpecific($mode.val());
      updateSubmitAndConfirm($mode.val());
    } else {
      toggleSpecific('specific_clients');
      updateSubmitAndConfirm('specific_clients');
    }
    var onInit = getOpt(options, 'onInit', null);
    if (typeof onInit === 'function') onInit(api);

    $scope.off('change.applicableMode', modeSelector)
      .on('change.applicableMode', modeSelector, function(){
        api.clearClients();
        toggleSpecific(this.value);
        updateSubmitAndConfirm(this.value);
        var onModeChange = getOpt(options, 'onModeChange', null);
        if (typeof onModeChange === 'function') onModeChange(this.value, api);
      });

    $scope.off('change.applicableConfirm', confirmSelector)
      .on('change.applicableConfirm', confirmSelector, function(){
        updateSubmitAndConfirm($mode.val());
      });

    $clients.off('change.applicableClients').on('change.applicableClients', function(){
      updateSubmitAndConfirm($mode.val());
      var ids = api.getSelectedClientIds();
      var onClientsChange = getOpt(options, 'onClientsChange', null);
      if (typeof onClientsChange === 'function') onClientsChange(ids, api);
    });
    
    return {
      getSelectedClientIds: getSelectedClientIds
    };
  }

  global.ApplicableToClients = ApplicableToClients;
})(this); 
/**
 * D42 Configuration Item Selector
 * Constructor function for handling D42 CI selection functionality
 */
function D42CiSelector(options) {
    // Initialize properties
    this.itemType = options.itemType;
    this.isHardwareFulfillment = options.isHardwareFulfillment;
    this.isNewRecord = options.isNewRecord;
    this.fieldsJSON = options.fieldsJSON || {};
    this.selectPlaceholder = options.selectPlaceholder || 'Select';
    this.configs = options.configs || {};
    
    // Internal state
    this.d42CiType = '';
    this.d42CiResult = '';
    this.d42CiSavedData = [];
    this.metaoptions = {};
    
    // Initialize
    this.init();
}

D42CiSelector.prototype.init = function() {
    this.setupInitialData();
    this.setupSavedData();
    this.loadMetaDataAndRender();
};

D42CiSelector.prototype.setupInitialData = function() {
    if (!this.isNewRecord) {
        if (this.configs.physicalsubtype_id) {
            this.d42CiType = 'physical_sub_type';
            this.d42CiResult = this.configs.physicalsubtype_id;
        } else if (this.isHardwareFulfillment) {
            if (this.configs.device_type_id) {
                this.d42CiType = 'device_type_id';
                this.d42CiResult = this.configs.device_type_id;
            } else if (this.configs.hardware_model_id) {
                this.d42CiType = 'hardware_model_id';
                this.d42CiResult = this.configs.hardware_model_id;
            }
        }
    }
};

D42CiSelector.prototype.setupSavedData = function() {
    if (this.d42CiType.length) {
        this.d42CiSavedData.push({
            name: this.d42CiType,
            operator: 'is',
            value: this.d42CiResult
        });
    }
};

D42CiSelector.prototype.constructSearchUrl = function(fieldType, searchTerm) {
    var url = '';
    
    if (fieldType === 'hardware_model_id') {
        return D42Util.buildAutocompleteUrl(url, '/api/_/itam/hardware/autocomplete', 'name', searchTerm);
    } else if (fieldType === 'physical_sub_type') {
        return D42Util.buildAutocompleteUrl(url, '/api/_/itam/physicalsubtype/autocomplete', 'physicalsubtype', searchTerm);
    }
    
    return url + (this.search_urls && this.search_urls[fieldType] ? this.search_urls[fieldType] : '') + searchTerm;
};

D42CiSelector.prototype.renderSelector = function() {
    
    jQuery('#d42-ci-selector').conditionFilter({
        'ignore_field_types': ['default_requester'],
        'fieldsJSON': this.fieldsJSON,
        'set_data': this.d42CiSavedData,
        'meta_data': this.metaoptions,
        "ops_list": {
            "choicelist": ["is"]
        },
        'captureAutocompleteText': true,
        'unique_selection': true,
        'searchable_fields': ['physical_sub_type', 'hardware_model_id'],
        'construct_search_url': jQuery.proxy(function(fieldType, searchTerm) {
            return this.constructSearchUrl(fieldType, searchTerm);
        }, this),
        'show_empty_row': true,
        'avoid_empty_row_focus': false,
        'maxLimit': 1,
        'placeholders': {
            'default': this.selectPlaceholder
        }
    });
};

D42CiSelector.prototype.loadMetaDataAndRender = function() {
    
    if (this.isHardwareFulfillment && this.d42CiType !== '' && this.d42CiResult !== 'ci_type_id') {
        var url = "/api/_/itam/2.0" + (this.d42CiType === 'physical_sub_type' ? '/physical_subtypes/' : '/hardwares/') + this.d42CiResult;
        
        jQuery.ajax({
            url: url,
            type: "get",
            success: jQuery.proxy(function(recordData) {
                if (recordData && recordData.name) {
                    this.metaoptions[this.d42CiType] = {};
                    this.metaoptions[this.d42CiType][this.d42CiResult] = recordData.name;
                }
            }, this),
            complete: jQuery.proxy(function() {
                this.renderSelector();
            }, this)
        });
    } else {
        this.renderSelector();
    }
};

// Public API
D42CiSelector.prototype.getData = function() {
    return {
        type: this.d42CiType,
        result: this.d42CiResult,
        savedData: this.d42CiSavedData
    };
};

D42CiSelector.prototype.destroy = function() {
    jQuery('#d42-ci-selector').empty();
};

D42CiSelector.setD42CiTypes = function() {
    var d42ConfigField = jQuery('#d42-ci-selector');

    // Default object with all keys (aligned with ITAM_FULFILL_CONFIG_ATTRIBUTES)
    var defaultObj = {
        physicalsubtype_id: '',
        device_type_id: '',
        hardware_model_id: ''
    };

    var selectedFulfillmentType = jQuery("input[name='fullfill_type']:checked").val();

    if(d42ConfigField.find('.filter-selected').length && d42ConfigField.conditionFilter('validate')) {
      jQuery('#d42-ci-selector input').prop('disabled', true);
      var d42TypeConfig = d42ConfigField.conditionFilter({
          fieldsJSON: D42FieldsConfig,
          get_data: true
      });

      if(selectedFulfillmentType === '0') {
        if (d42TypeConfig.length) {
            switch (d42TypeConfig[0].name) {
              case 'physical_sub_type':
                defaultObj.physicalsubtype_id = d42TypeConfig[0].value;
                break;
              case 'hardware_model_id':
                defaultObj.hardware_model_id = d42TypeConfig[0].value;
                break;
              case 'device_type_id':
                defaultObj.device_type_id = d42TypeConfig[0].value;
                break;
              default:
                // If another key, set it dynamically
                defaultObj[d42TypeConfig[0].name] = d42TypeConfig[0].value;
            }
          }

          jQuery(".software-list-select").select2("val", '')
      }
    }

    // Append hidden inputs for all keys in defaultObj
    Object.entries(defaultObj).forEach(function([key, value]) {
      jQuery('<input>', {
        type: 'hidden',
        name: `catalog_item[${key}]`,
        value: value
      }).appendTo('#catalogItem');
    });
};

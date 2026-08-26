var AssetInterface = ProtoClass.create({
    initialize: function() {
        this.account_data = window.account_attributes;
        this.interFaceTypeMap = {
            "toggleVisbility": "toggleFieldVisibility"
        }
    },

    hideElement: function(options) {
        var _state = this.success_state,
            _options = {};
        if (options.id in MarketplaceConstants.interfaceNameMap[page_type].toggleVisbility || this.checkCustomField("toggleVisbility", options)) {
            _options = jQuery.extend({}, options, MarketplaceConstants.interfaceNameMap[page_type].toggleVisbility[options.id])
            this[MarketplaceConstants.interfaceNameMap[page_type].toggleVisbility[options.id].handler].call(this, _options, false);
        } else
            _state = this.failure_state;
        return _state;
    },

    showElement: function(options) {
        var _state = this.success_state,
            _options = {};
        if (options.id in MarketplaceConstants.interfaceNameMap[page_type].toggleVisbility || this.checkCustomField("toggleVisbility", options)) {
            _options = jQuery.extend({}, options, MarketplaceConstants.interfaceNameMap[page_type].toggleVisbility[options.id])
            this[MarketplaceConstants.interfaceNameMap[page_type].toggleVisbility[options.id].handler].call(this, _options, true);
        } else
            _state = this.failure_state;
        return _state;
    },

    checkCustomField: function(interFaceType, options) {
        var field_name = options.id.toLowerCase(),
            field_name = field_name.replace(/&/g, "amp").replace(/[^\w\s]/g, "").trim().replace(/\s/g, "_") + "_" + this.account_data.account_id;
            field_name = field_name.replace(/_+/g, "_");
            custom_field = jQuery("[data-domhelper-name='" + field_name + "']").length || jQuery("[data-domhelper-name='cf_" + field_name + "']").length;
        if (jQuery("[data-domhelper-name='cf_" + field_name + "']").length)
            field_name = "cf_" + field_name;
        if (custom_field) {
            MarketplaceConstants.interfaceNameMap[page_type][interFaceType][options.id] = {
                handler: this.interFaceTypeMap[interFaceType],
                fieldValue: field_name
            }
            return true;
        }
         else
            return false;
    },

    toggleFieldVisibility: function(options, _bool) {
        jQuery("[data-domhelper-name='" + options.fieldValue + "']").parents("li").toggle(_bool);
        if (options.id === 'update')
        {
            jQuery("[data-domhelper-name='" + options.fieldValue + "']").parent("div").toggle(_bool);
        }
    },

    toggle: function (options) {
        return this.failure_state;
    }

})

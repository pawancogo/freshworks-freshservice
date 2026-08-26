
var InterfaceAPI = ProtoClass.create({
    initialize: function() {
        var mod_map = {
            "asset": AssetInterface
        };
        this.success_state = {
            message: "OK"
        };
        this.failure_state = {
            message: "Error"
        };
        this.timeout_state = {
            message: I18n.t('js_translations.marketplace.promise_timeout')
        };
        this.originalInitialize = this.initialize;
        if (mod_map[page_type])
            InterfaceAPI.prototype = Object.fs_extend(this, new mod_map[page_type]());
    },

    showModal: function(options, element) {
        jQuery('body').append('<div class="mkp-dialog-backdrop modal-backdrop fade in"></div><div id="mkp-dialog-modal"><div class="modal-header"><a href="javascript:void(0)" class="mkp-modal-close ficon-close"></a><h3 id="dataConfirmLabel">' + options.title + '</h3></div><div class="modal-body"></div></div>');
        jQuery('#mkp-dialog-modal .modal-body').append(element);
        var slide_obj = (jQuery("html").attr('dir') === "rtl") ? { "left": "0" } : { "right": "0" };
        jQuery("#mkp-dialog-modal").animate(slide_obj, 250, function() {
            jQuery("body").addClass("mkp-modal-open");
        });
        jQuery(".mkp-modal-close").off('click').on('click', function(e) {
            e.preventDefault();
            jQuery("body").removeClass("mkp-modal-open");
            jQuery("#mkp-dialog-modal,.mkp-dialog-backdrop").remove();
            jQuery(document).trigger('mkpModalClose');
        });
        return this.success_state;
    },

    showConfirm: function(options) {
        var modalTitle = options.title || MarketplaceConstants.MODAL_CONFIG.confirmation.title,
            saveLabel = options.saveLabel || MarketplaceConstants.MODAL_CONFIG.confirmation.saveLabel,
            cancelLabel = options.cancelLabel || MarketplaceConstants.MODAL_CONFIG.confirmation.cancelLabel,
            self = this;
        return new Promise(function(resolve, reject) {
            jQuery('body').append('<div id="dataConfirmModal" class="modal freshdialog-alert" role="dialog" aria-labelledby="dataConfirmLabel" aria-hidden="true"><div class="modal-header"><button type="button" class="close" data-dismiss="modal" aria-hidden="true"></button><h3 id="dataConfirmLabel">' + modalTitle + '</h3></div><div class="modal-body">' + options.message + '</div><div class="modal-footer"><button class="btn" data-dismiss="modal" aria-hidden="true" id="dataConfirmCancel">' + cancelLabel + '</button><a class="btn btn-primary" id="dataConfirmOK">' + saveLabel + '</a></div></div>');
            jQuery('#dataConfirmModal').modal({ show: true });
            jQuery('#dataConfirmCancel').on('click', function(e) {
                reject({ "message": cancelLabel });
                jQuery('#dataConfirmModal').modal('hide');
            });
            jQuery("#dataConfirmOK").on("click", function(e) {
                resolve({ "message": saveLabel });
                jQuery('#dataConfirmModal').modal('hide');

            });
            jQuery('#dataConfirmModal').on('hidden', function(e) {
                jQuery('#dataConfirmModal').remove();
                clearTimeout(timeOutRequest);
            });
            var timeOutRequest = setTimeout(function() {
                resolve(self.timeout_state);
            }, MarketplaceConstants.MODAL_CONFIG.confirmation.modalTimeout);
        });
    },

    showNotify: function(options) {
        var target = jQuery('body').hasClass('ember-application-body') ? '#ember-body-content' : '#body-container';
        ItilUtil.showToastr(options.message, ( options.type ? options.type : "info" ), null, null, null, target);
        return this.success_state;
    },

    closeInstance: function(data) {
        jQuery('.mkp-modal-close').trigger('click');
    },

    resize: function(data) {
        var _this =this;
        return new Promise(function(resolve, reject) {
            var height=data.height;
            var iframe  = jQuery('#'+data.instanceId)[0];
            var percent = [];
            var viewPort = [];
            if (typeof(height) === 'string') {
                height = height.toLowerCase();
                percent = height.split('%');
                viewPort = height.split('vh');
                height = height.split('px')[0];
            }
            if ((percent.length > 1 && !isNaN(percent[0]) && percent[1].length === 0)
                || (viewPort.length > 1 && !isNaN(viewPort[0] && viewPort[1].length === 0))) {
                height = percent.length > 1 ? percent[0] : viewPort[0];
                height = height > MarketplaceConstants.InstanceApiConfig.max_height_percent ? MarketplaceConstants.InstanceApiConfig.max_height_percent : height;
                iframe.parentElement.style.paddingBottom = percent.length > 1 ? height+'%' : height+'vh';
                iframe.parentElement.style.height = 0;
                if(viewPort.length > 1) 
                    iframe.style.maxHeight = height+'vh';
                if(iframe.parentElement.classList.contains('modal-body')){
                    iframe.parentElement.classList.add('percentModal'); 
                }
                resolve({ message: I18n.t('js_translations.marketplace.confirm_default_ok') });
            } else if (!isNaN(height)) {
                height = height > MarketplaceConstants.InstanceApiConfig.max_height ? MarketplaceConstants.InstanceApiConfig.max_height : height;
                height = height < MarketplaceConstants.InstanceApiConfig.min_height ? MarketplaceConstants.InstanceApiConfig.min_height : height;
                iframe.style.maxHeight = height+'px';
                iframe.parentElement.style.height = height+'px';
                if (!iframe.parentElement.classList.contains("cti_app_content"))
                    iframe.parentElement.style.paddingBottom = '10%';
                resolve({"message":I18n.t('js_translations.marketplace.confirm_default_ok')}) ;
            } else {
                resolve({"message":I18n.t('js_translations.marketplace.errors.invalid_height')});
            }
        });
    },

    showCtiElement: function(options) {
        var _options = jQuery.extend({}, options, { visibility : true });
        return this.performCtiAction('setVisibility', _options);
    },

    hideCtiElement: function (options) {
        var _options = jQuery.extend({}, options, { visibility : false });
        return this.performCtiAction('setVisibility', _options);
    },

    performCtiAction: function(action, options) {
        var _state = this.success_state,
            _options = {},
            _globalCtiActionHandlers = MarketplaceConstants.interfaceNameMap['global']['cti'][action] || {};

        if (options.id in _globalCtiActionHandlers) {
            _options = jQuery.extend({}, options, _globalCtiActionHandlers[options.id])
            this[_globalCtiActionHandlers[options.id].handler].call(this, _options);
        } else {
            _state = this.failure_state;
        }

        return _state;
    },

    setCtiElementVisibility: function (options) {
        var visibility = options.visibility;
        jQuery("[data-domhelper-name='" + options.elementName + "']").toggleClass("hide", !visibility);
    },

    toggleMissedCall: function (options) {
        var value = options.value || '';
        var visibility = options.visibility;
        var maxMissedCallCnt = MarketplaceConstants.MAX_CTI_MISSED_CALL_COUNT;

        jQuery("[data-domhelper-name='" + options.elementName + "']").html(value > maxMissedCallCnt ? maxMissedCallCnt + '+' : value);
        jQuery("[data-domhelper-name='" + options.elementName + "']").toggleClass("hide", !visibility);
    },

    openTicket: function (options) {
        var _state = this.success_state;

        if (options.id) {
            this.openTicketInEmber(options);
        } else {
            _state = this.failure_state;
        }

        return _state;
    },

    openRequester: function (options) {
        var _state = this.success_state;

        if (options.id) {
            jQuery.pjax({url: '/itil/requesters/'+options.id, container: '#body-container', timeout: -1});
        } else {
            _state = this.failure_state;
        }

        return _state;
    },

    openTicketInEmber: function (options) {
        var url = `/a/tickets/${options.id}`;

        var anchor = jQuery('<a/>', {
            'href': url,
            'data-pjax': '#ember-body-content',
            'data-ember-transition': ItilUtil.protoJSONStringify({
                'name': 'tickets.show.index',
                'models': `${options.id}`
            })
        });

        var container = jQuery('<div/>', {
            'class': 'mkp-pjax-anchor-container'
        });

        container.append(anchor);

        jQuery(container).pjax('a[data-pjax]'); // Enabling pjax on link in container
        anchor.click();
    }
});
ExtRequestedForLookup = function(options) {};

ExtRequestedForLookup.prototype = {
    enableRequestForLookupSearch: function(opts) {
        var autocomplete_container = document.querySelector('.request-for-search'),
            itemId = opts.serviceData.id,
            fsMapAttr = opts.serviceData.requested_for && opts.serviceData.requested_for.api_config && opts.serviceData.requested_for.api_config.fs_map_attr && opts.serviceData.requested_for.api_config.fs_map_attr.id,
            inputClass = '',
            debounceDelay,
            neglectTimeout;
        if (fsMapAttr !== undefined) {
            inputClass = 'required';
            debounceDelay = 1000;
            neglectTimeout = true;
        } else {
            inputClass = 'required email';
            debounceDelay = 300;
            neglectTimeout = false;
        }
        var extLookupRequest;
        var emailAutoComplete = new PowerSelect({
            el: autocomplete_container,
            autocomplete: true,
            ajax: {
                url: API_URLS.search.ext_lookup,
                data: function(t) {
                    return {
                        q: t,
                        item_id: itemId
                    }
                },
                beforeSend: function(xhr){
                  if (extLookupRequest){
                    extLookupRequest.abort();
                    extLookupRequest = false;
                  }
                  extLookupRequest = xhr;
                },
                method: 'GET'
            },
            enableDebounce: true,
            neglectPromiseTimeout: neglectTimeout,
            debounceDelay: debounceDelay,
            templateData: function(data) {
                return data.results.map(function(requester) {
                    var objectKeys = Object.keys(requester);
                    // length is checked 3 we will be having only these keys - display_attr, ext_map_attr, field_type.
                    if (objectKeys.length == 3 && objectKeys.includes('display_attr')) {
                        return {
                            text: requester.display_attr,
                            val: requester.display_attr,
                            ext_lookup: true,
                            fs_map_attr: fsMapAttr,
                            ext_map_val: requester.ext_map_attr,
                            field_type: requester.field_type
                        }
                    } else {
                        return {
                            text: '<b>' + requester.value + '</b><div>' + requester.email + '</div>',
                            val: requester.email
                        }
                    }
                });
            },
            customOnOptionSelect: function(event, selectUi) {
                event.stopImmediatePropagation();
                var targetElement = selectUi.getTargetOption(event.target),
                    index = parseInt(targetElement.getAttribute('data-index')),
                    remoteValue = selectUi.remoteData[index];
                jQuery('.request-for-search').attr('data-field-value', remoteValue.val);
                if (remoteValue.ext_lookup) {
                    var queryString;
                    if (remoteValue.field_type == 'custom_number' || remoteValue.field_type == 'default_reporting_manager' || remoteValue.field_type == 'default_location_id') {
                        queryString = remoteValue.fs_map_attr + ":" + remoteValue.ext_map_val;
                    } else {
                        queryString = remoteValue.fs_map_attr + ":" + "'" + remoteValue.ext_map_val + "'";
                    }
                    performServerCall({
                        url: API_V2_PATH + API_URLS.search.requester_search + queryString,
                        type: "GET"
                    }, true).then(function(res) {
                        if (res.requesters && res.requesters.length) {
                            if (window.serviceRequestBRFormValidator) {
                                opts.fetchBRUserDetails(res.requesters[0].primary_email, "requested_for");
                            }
                            selectUi.selectedOption = selectUi.remoteData[index];
                            selectUi.optionsSelectedIndex = index;
                            selectUi.selectedRemoteText = targetElement.innerText.trim();
                            jQuery('#place-request-form #requested_for_id').val(res.requesters[0].id);
                            if (!selectUi.isMultiselect) {
                                selectUi.searchTextbox.value = selectUi.selectedRemoteText;
                            }
                            opts.closeRequestForSearch(selectUi);
                            selectUi.sendChange({
                                el: event.target,
                                data: selectUi.selectedOption
                            });
                        } else {
                            opts.closeRequestForSearch(selectUi);
                            jQuery('#requested_for').val('');
                        }
                    }).catch(function(error) {
                        opts.closeRequestForSearch(selectUi);
                        jQuery('#requested_for').val('');
                    });
                } else {
                    selectUi.selectedOption = selectUi.remoteData[index];
                    selectUi.optionsSelectedIndex = index;
                    selectUi.selectedRemoteText = targetElement.innerText.trim();
                    if (!selectUi.isMultiselect) {
                        selectUi.searchTextbox.value = selectUi.selectedRemoteText;
                    }
                    opts.closeRequestForSearch(selectUi);
                    selectUi.sendChange({
                        el: event.target,
                        data: selectUi.selectedOption
                    });
                }
            },
            inputName: 'requested_for',
            inputId: 'request-someone-input',
            inputClass: inputClass,
            placeholder: I18n.t('portal.tickets.email'),
            escapeMarkup: true,
            value: ''
        });
        var reqField = document.getElementById('request-someone-input');
        autocomplete_container.addEventListener('click', function() {
            reqField.value = emailAutoComplete.selectedOption.val;
        });
        autocomplete_container.addEventListener('update', function() {
            reqField.value = emailAutoComplete.selectedOption.val;
        });
    }
}
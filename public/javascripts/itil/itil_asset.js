!(function($) {
    window.AssetView = function(options) {
        var globals = {
            FILTER_MODEL_NAME: "Cmdb::ConfigItem",
            WORKSPACE_ID_FOR_NON_ESM: '2',
            DEFAULT_ASSET_VIEW: "all_assets",
            SEARCH_SUPPORTED_VIEWS: ['all_assets', 'trash'],
            DEFAULT_TIME_VAL: current_user_time_format['set_midnight'],
            ACCOUNT_FORMAT: null,
            DEFAULT_COLUMNS: [{
                "name": "name",
                "label": "Name",
                "position": 1,
                "selected": true
            }, {

                "name": "ci_type_name",
                "label": "CI Type",
                "position": 2,
                "selected": true
            }, {
                "name": "location_name",
                "label": "Location",
                "position": 3,
                "selected": true
            }, {
                "name": "used_by",
                "label": "Used By",
                "position": 4,
                "selected": true
            }, {
                "name": "department_name",
                "label": "Department",
                "position": 5,
                "selected": true
            }, {
                "name": "agent_name",
                "label": "Managed By",
                "position": 6,
                "selected": true
            }, {
                "name": "impact",
                "label": "Impact",
                "selected": false,
                "position": 7
            }],
            COLUMN_FILTER_URL: "/cmdb/asset_personalised_columns_view/show?id=",
            ASSOCIATED_ENTITIES_URL: {
                "used_by": "/users/",
                "department_name": "/itil/departments/",
                "agent_name": "/users/",
                "group_name": "/groups/",
                "product": "/itil/products/",
                "vendor": "/itil/vendors/",
                "created_user_name": "/users/",
                "last_updated_user_name": "/users/"
            },
            SORT_TIME_OUT_DURATION: 10000,
            MAXIMUM_COLUMN_LIMIT: 10,
            MAX_SOURCES_DISPLAY_COUNT: 2,
            ci_type_id: null,
            trash: false,
            filter_name: null,
            isRTL: false,
            oTable: null,
            mdataId: null,
            asset_fetch_call: null,
            queryType: 'filter',
            current_tree_value: null,
            parse_all_fields: false,
            is_custom_filter: false,
            is_unsaved: false,
            chk_boxes: [],
            filter_data_array: [],
            current_view_label: '',
            filter_wf_order_option: "created_at",
            filter_wf_order_type: "desc",
            current_view_visibility: "1",
            filter_save_url: "/wf/asset_filter/save_filter",
            label_display_info: "<label class='bulk_update_info'></label>",
            sort_time_out: null,
            GLOBAL_WORKSPACE_ID: '1'
        };
        var doms = {
            cmdb_tree: "#cmdb-tree",
            asset_list_view: "#views_list .asset_list_view",
            assets_quick_view: ".assets_quick_view",
            data_table: "#cmdb_data_table",
            delete_btn: "#delete",
            restore_btn: "#restore",
            destroy_btn: "#destroy",
            bulk_update_btn: "#bulk_update",
            asset_more_options_btn: '#asset-more-btn',
            asset_move_btn: '#asset-move-btn',
            filter_toggle_btn: '.slider_btn',
            bulk_print_asset_tag: "#bulk_barcodes",
            clear_trash_btn: "#clear_trash",
            data_table_search: ".dataTables_filter input",
            view_list: "#views_list",
            slider_btn: "#sliding",
            asset_view_search: "#cmdb_data_table_filter",
            reset_asset_filter: "#reset_asset_filter",
            cancel_asset_filter: "#cancel_asset_filter",
            condition_dropdown: "#more_options",
            numeric_field: ".cost_value_field input.number_field",
            filter_fields: ".main_content input.filter_item,.main_content select.filter_item:not('.nested_field'),.main_content .requester.filter_item,.main_content .custom_lookup.filter_item,.main_content .products_filter.filter_item,.main_content .vendors_search.vendors_filter.filter_item,.main_content .department.filter_item, .main_content #workspace_id",
            filter_form: ".main_content .filter_form",
            ci_type_dropdown: "#asset_type_option #ci_type_id",
            save_filter_option: "#save_filter_option",
            save_as_filter_option: "#save_as_filter_option",
            save_filter_form: "#filter_save_dialog-submit",
            view_label_dom: ".title.view_name",
            unsaved_label_dom: ".title.view_name span.unsaved_star",
            active_view_selected: ".title.view_name .link-item a#active_filter",
            loading_div: "#load_cont",
            type_fields_container: "#type_fields_container",
            edit_filter_option: "#edit_filter",
            delete_filter_btn: "#delete_filter",
            bulk_edit_form: "#bulk_update_config_items",
            bulk_move_to_form: '#move_to_update_config_items',
            bulk_edit_fields: "#bulk_update_config_items select.field,#bulk_update_config_items input.field",
            bulk_edit_checkbox: "#bulk_update_config_items input.update-check-for-fields",
            bulk_edit_submit: "#bulk_update_config_items #bulk-submit",
            bulk_edit_ci_type: "#bulk_update_config_items #cmdb_config_item_ci_type_id",
            bulk_edit_product_field: "#bulk_update_config_items input.new_product",
            bulk_edit_vendor_field: `#bulk_update_config_items ${ options.newVendorComponentEnabled ? 'input.vendor': 'select.vendor'}`,
            bulk_edit_department_field: "#cmdb_config_item_department_id",
            bulk_edit_date_time: "#bulk_update_config_items .datepair.date",
            column_customizer_cont: "#column_customization",
            filter_parent_container: "#asset_filter .filter_parent_container",
            asset_filter_container: "#asset_filter .filter_parent_container .asset_filter_container",
            asset_hierarchy_container: "#asset_filter .filter_parent_container .asset_hierarchy_container",
            cmdb_container: '.cmdb_container',
            asset_filter_pane: '#leftcol'
        };
        this.options = $.extend({}, globals, doms, options);
    }
    AssetView.prototype = {
        init: function() {
            this.DataTableCustomization();
            this.unbind_events();
            this.attachEventHandlers();
        },

        // Initialise the hierarchy tree
        initJSTree: function() {
            var _this = this;
            if ($('html').attr('dir') === 'rtl')
                _this.options.isRTL = true;
            _this.options.ci_type_id = null; // Reset CI TYPE ID on pjax call
            $(_this.options.cmdb_tree).jstree({
                "json_data": {
                    "data": [
                        _this.options.ci_types
                    ]
                },
                "plugins": ["themes", "json_data", "ui"],
                "core": { "rtl": _this.options.isRTL }
            }).bind("select_node.jstree", function(e, data) {
                // this function populates the ci_type_dropdown on selecting any of the tree nodes
                var ci_type_value = $(data.args[0]).find('i').data('id');
                var $ci_type_dropdown = $(_this.options.ci_type_dropdown);
                _this.close_hierarchy_modal(function() {
                    $ci_type_dropdown.select2("val", ci_type_value).trigger('change');
                });
            });
        },
        DataTableCustomization: function() {
            // Data Table pagination customization
            $.fn.dataTableExt.oPagination.custom_buttons = {
                "fnInit": function(oSettings, nPaging, fnCallbackDraw) {
                    nPrevious = $('<span class="prev_page"><span><i class="ficon-chevron-previous"></i></span></span>');
                    nNext = $('<span class="next_page"><span><i class="ficon-chevron-next"></i></span></span>');
                    $(nPaging).append(nPrevious, nNext).addClass("toolbar_pagination");
                    $(nPrevious).bind('click', function() {
                        oSettings.oApi._fnPageChange(oSettings, "previous");
                        fnCallbackDraw(oSettings);
                    });
                    $(nNext).bind('click', function() {
                        oSettings.oApi._fnPageChange(oSettings, "next");
                        fnCallbackDraw(oSettings);
                    });
                },
                "fnUpdate": function(oSettings, fnCallbackDraw) {
                    if (!oSettings.aanFeatures.p)
                        return;
                    /* Loop over each instance of the pager */
                    var an = oSettings.aanFeatures.p;
                    for (var i = 0, iLen = an.length; i < iLen; i++) {
                        var buttons = an[i].getElementsByTagName('span');
                        if (oSettings._iDisplayStart === 0)
                            $(buttons[0]).attr("class", "prev_page disabled");
                        else
                            $(buttons[0]).attr("class", "prev_page");
                        if (oSettings.fnDisplayEnd() == oSettings.fnRecordsDisplay())
                            $(buttons[2]).attr("class", "next_page disabled");
                        else
                            $(buttons[2]).attr("class", "next_page");
                    }
                }
            }
        },
       
        showDeleteInfoMessage: function (isAssociated) {
            _this = this;
            var confirmationText =  isAssociated? _this.options.data_lang.delete_confirm_msg_with_status_page_service : _this.options.data_lang.delete_confirm_msg
            var itemsToDel = _this.checkedItems(),
            table_settings = _this.options.oTable.fnSettings(),
            page,
            delete_btn = $(this);
            if (table_settings._iDisplayLength == 0) {
                page = 1;
            }
            else {
                page = table_settings._iDisplayStart / table_settings._iDisplayLength + 1;
                if (confirm(confirmationText)) {
                    $.ajax({
                        url: '/cmdb/items/multiple',
                        data: { '_method': 'delete', ids: itemsToDel, page: page },
                        type: "POST",
                        datatype: "JSON",
                        beforeSend: function(){
                            delete_btn.addClass("disabled")
                            .html('<img src="/images/animated/ajax-loader.gif" />');
                            $(_this.options.bulk_print_asset_tag).addClass("disabled");
                            $(_this.options.bulk_update_btn).addClass("disabled");
                        },
                        success: function(response) {
                            if (response.err_count != undefined)
                                _this.displayFlashNotice('<p>' + (_this.options.chk_boxes.length - response.err_count) + " " + _this.options.data_lang.trash_label_cmdb + " " + response.message + '</p>');
                            else
                                _this.displayFlashNotice('<p>' + _this.options.chk_boxes.length + " " + _this.options.data_lang.trash_label_cmdb + '</p>');
                        },
                        complete: function(){
                            delete_btn.html(_this.options.data_lang.delete_ci);
                        }
                    });
                }
            }
        },

        assetsWorkspaceIds: function (itemsToDel, moveAsset, assetWorkspaceID) {
            isStatusPageComponentAssociated(itemsToDel, this.allAssets, assetWorkspaceID, this.options.isStatuePageFeatureEnabled).then(function(isAssociated) {
                if(moveAsset) {
                    if(isAssociated) jQuery('#show_info_message').show();
                }
                else {
                    jQuery('#show_info_message').hide();
                    this.asset_view.showDeleteInfoMessage(isAssociated);
                }
            });
        },

        toggleExportButton: function(){
            var _this = this;
            var options = _this.options;
            var globalWorkspaceId = +options.GLOBAL_WORKSPACE_ID;
            var exportPrivilegedWorkSpaces = options.exportPrivilegedWorkSpaces;
            var shouldShowExport = false;
        
            if (_this.options.export_ci_privilage) { 

                var  workspaceId;
                
                if(_this.options.filter_data_array.length === 0) {
                    //on initial load/re-loads filter_data_array will be empty
                    //when all workspaces is selected filter_data_array will be empty
                    workspaceId = +$('#workspace_id').val();
                }
                else {
                    var workspaceFilter = _this.options.filter_data_array.find(function(obj) {
                        return obj['condition'] === 'workspace_id';
                    });
                    workspaceId = workspaceFilter ? +workspaceFilter.value : globalWorkspaceId;
                }
        
                if (workspaceId && workspaceId !== globalWorkspaceId) {
                    shouldShowExport = exportPrivilegedWorkSpaces.some(function(id) {
                        return id === workspaceId || id === globalWorkspaceId;
                    });
                } else {
                    shouldShowExport = !!exportPrivilegedWorkSpaces.length;
                }
            }
        
            $("#export_cis").toggleClass("hide", !shouldShowExport);

        },

        initDataTable: function(_filter_name, _header, _column, _sort, _search, isCookieNotSet) {
            // Data Table init
            var is_rendered = false,
                _this = this,
                _settings;
            _this.options._thismdataId = 0;
            _this.options.trash = _filter_name == 'trash';
            _search = _this.options.SEARCH_SUPPORTED_VIEWS.includes(_filter_name);
            $(_this.options.cmdb_container).toggleClass('trash-view', _this.options.trash);
            $(_this.options.filter_toggle_btn).toggle(!_this.options.trash);
            _this.options.oTable = $(_this.options.data_table).dataTable({
                "sAjaxSource": "/cmdb/items/filter_cis",
                "sServerMethod": "POST",
                "fnServerData": function(sSource, aoData, fnCallback) {
                    if (_this.options.ci_type_id)
                        aoData.push({ "name": "ci_type_id", "value": _this.options.ci_type_id });
                    if (_this.options.trash) {
                        aoData.push({ "name": "trash", "value": true });
                        $("#restore, #destroy").removeClass("hide");
                        $(".import, .add_new, #export_cis").addClass("hide");
                        $("#delete").addClass("hide");
                    }
                    if (_filter_name !== "undefined" && _filter_name !== null)
-                        aoData.push({ "name": "filter_name", "value": $(_this.options.ci_type_dropdown).data("dirty") ? "" : _filter_name });
                    _settings = _this.options.oTable.fnSettings();
                    aoData.push({"name": "iSortCol_0_name", "value": _settings.aoColumns[_settings.aaSorting[0][0]].mData });
                    aoData.push({"name": "ci_type_changed", "value": (String(_this.custom_get_cookie("asset_data", "ci_type_changed") == "true"))});
                    aoData.push({"name": "is_custom_column", "value": (String(_this.custom_get_cookie("asset_data", "is_custom_column") == "true"))});
                    aoData = _this.construct_filter_params(aoData);
                    if ( _this.options.is_custom_filter && _.isEmpty(_this.options.filter_data_array) )
                        aoData.push({ "name": "empty_data", "value": true });
                    if (_this.options.asset_fetch_call)
                        _this.options.asset_fetch_call.abort();
                    _this.options.asset_fetch_call = $.post(sSource, aoData, function(json) {
                        _this.allAssets = json.aaData
                        if(json.hasOwnProperty('success') && !json.success) {
                            window.location.href = '/cmdb/items';
                        }
                        else{ 
                            if(_this.options.trash !== true) {
                                _this.toggleExportButton();
                            }
                            
                            $("#rightCol .content").removeClass("hide");
                            fnCallback(json);
                            _this.set_table_dimension(json);
                            $("#rightCol #table_load_cont").addClass("hide");
                            _this.selectAllInit();
                            if (typeof(_this.options.trash) !== "undefined" && _this.options.trash)
                                (json.iTotalRecords != 0) ? $("#clear_trash").removeClass("hide") : $("#clear_trash").addClass("hide");
                            ItilUtil.handleEllipsis();
                        }
                        if(isCookieNotSet) 
                                _this.toggle_unsaved_view((_this.custom_get_cookie("asset_data", "unsaved_view") == "true"));

                    }, 'json');
                },
                "bFilter": _search,
                "bProcessing": false,
                "sScrollX": "100%",
                "bScrollCollapse": false,
                "bServerSide": true,
                "aoColumns": _header,
                "sDom": '<"tbl-ctrls clearfix"<"custom_buttons floatl">' + 'f' + (!_this.options.isRTL ? "R" : "") + 'pirt>',
                "oLanguage": {
                    "sPrevious": "",
                    "sNext": "",
                    "sSearch": "",
                    "sInfo": ""+ _this.options.data_lang.showing_label +" _START_ "+ _this.options.data_lang.showing_to_label +" _END_ "+ _this.options.data_lang.showing_of_label +" _TOTAL_"
                },
                "sPaginationType": "custom_buttons",
                "iDisplayLength": 50,
                "sProcessing": "",
                "multipleSelection": true,
                "aoColumnDefs": _column,
                "aaSorting": _sort,
                "fnPreDrawCallback": function() {
                    return is_rendered;
                },
                "fnDrawCallback": function() {
                    _this.toggleFilterOrSearch();
                }
            });
            is_rendered = true;
            _this.options.oTable.fnDraw();

            //Embedding Actions & Delete Buttons into the datatable
            if (_this.options.delete_ci_privilage) {
                $('.custom_buttons').append('<a id="delete" class="btn disabled ' + (_this.options.trash ? "hide" : "") + '">' + _this.options.data_lang.delete_ci + '</a>');
                $('.custom_buttons').append('<a id="restore" class="btn disabled ' + (!_this.options.trash ? "hide" : "") + '">' + _this.options.data_lang.cmdb_restore + '</a>');
                $('.custom_buttons').append('<a id="destroy" class="btn disabled ' + (!_this.options.trash ? "hide" : "") + '">' + _this.options.data_lang.perm_delete_ci + '</a>');
            }
            //Bulk Update
            // TODO [CLEANUP_CLASSIC_UI]: Remove data-width from rel="freshdialog" below
            if (_this.options.manage_ci_privilage) {
                $('.custom_buttons').append(
                    '<a id="bulk_update" href="' + _this.options.update_fields_form_path + (_this.options.ci_type_id ? "?ci_type_id=" + _this.options.ci_type_id : "") + '" data-target="#bulk" rel="freshdialog" data-destroy-on-close="true" data-width="700px" data-classes="modal-large" class="btn disabled ' + (_this.options.trash ? "hide" : "") + '" title="' + _this.options.data_lang.bulk_update + '" data-submit-label="'+ _this.options.data_lang.bulk_update_button+'"" data-submit-loading="'+_this.options.data_lang.bulk_updating+'" data-close-label="'+_this.options.data_lang.bulk_cancel_button +'" >' + _this.options.data_lang.bulk_update + '</a>'
                );
            }
            var new_ci_path = _this.options.cmdb_new_path
            if(_this.options.ci_type_id){
                new_ci_path = new_ci_path + "?ci_type_id=" + _this.options.ci_type_id
            } 
            $('#ci_new_btn').attr('href', new_ci_path);
            if(!_this.options.trash && _this.options.isMultiWsMode && _this.options.manage_ci_privilage){
                button = "<div id='asset-convert-btns'>\
                <span id='asset-more-btn', class='btn disabled ficon-more'></span>\
                <ul class='convert-agents-type dropdown-menu'>\
                        <li id='asset-move-btn' class='asset-additional-btn disabled'>" + _this.options.data_lang.moveButtonLabel + "</li>\
                        <li id='bulk_barcodes' class='asset-additional-btn disabled'>" + _this.options.data_lang.bulk_barcodes + "</li>\
                          </div>"
                $('.custom_buttons').append(button)
            }else{
                //Bulk Barcode
                if (_this.options.view_ci_privilege){
                    $('.custom_buttons').append('<a id="bulk_barcodes" href="#" class="btn disabled ' + (_this.options.trash ? 'hide' : '') + '">' + _this.options.data_lang.bulk_barcodes + '</a>');
                }
            }
            //Search field placeholder
            $(_this.options.data_table_search).attr('placeholder', _this.options.data_lang.search_placeholder);
        },
        set_table_dimension: function(_data) {
            $(".dataTables_scrollBody").css('height', '100%').addClass('overflow_XY');
        },
        select_node_in_tree: function(_node) {  
            var hash = _node || this.options.current_tree_value;    
            if (hash) hash = hash.toLowerCase();    
            if ($("[data-name=" + hash + "]").length > 0) { 
                $("[data-name=" + hash + "]").trigger("click"); 
                $("#asset_views").removeClass('active');    
                $("#cmdb_tree_struct").addClass('active');  
            } else  
                this.render_column_reorder("all_assets", true); 
        },
        selectAllInit: function() {
            var _this = this;
            $(document).off('.custom_select').on("click.custom_select", '#select_all', function() {
                var checkAll = $(this).prop('checked');
                if (checkAll) {
                    if (_this.options.oTable.fnSettings()._iRecordsTotal > 0) {
                        _this.showOptions();
                        $('.chkbox').prop('checked', true);
                        if (window.mode === 'modern-ui') {
                            $('.chkbox').closest('tr').addClass('is-selected');
                        }
                    }
                } else {
                    _this.hideOptions();
                    $('.chkbox').removeAttr('checked');
                    _this.options.chk_boxes = [];
                    if (window.mode === 'modern-ui') {
                        $('.chkbox').closest('tr').removeClass('is-selected');
                    }
                }
            });
            $(document).on("click", "#noticeajax .close", function() {
                $("#noticeajax").hide();
            });
            $('.chkbox').off('.custom_chk').on('click.custom_chk', function() {
                if (window.mode === 'modern-ui') {
                    $(this).closest('tr').toggleClass('is-selected', $(this).is(':checked'));
                  }
                $('.chkbox:checked').length == 0 ? _this.hideOptions() : _this.showOptions();
                if ($('.chkbox').length == $('.chkbox:checked').length)
                    $('#select_all').prop('checked', true);
                else {
                    $('#select_all').removeAttr('checked');
                    _this.options.chk_boxes = [];
                }
            });
        },
        checkedItems: function() {
            var _this = this;
            $('.chkbox:checked').each(function(index) {
                _this.options.chk_boxes[index] = $(this).attr('id');
            });
            return _this.options.chk_boxes;
        },
        resetItems: function() {
            var _this = this;
            $('#select_all:checked').removeAttr("checked");
            $('.chkbox:checked').removeAttr("checked");
            _this.hideOptions();
            _this.options.chk_boxes = [];
        },
        displayFlashNotice: function(msg, prevent_refresh, prevent_close) {
            var _this = this;
            if (!prevent_refresh){
                _this.options.oTable.fnClearTable();
            }
            toastr.success(msg);
            if (!prevent_refresh){
                _this.resetItems();
            }
        },
        toggleFilterOrSearch: function() {
            // Search + Filter combinations in All assets view
            // If search is cleared/applied toggle filter
            // If search is applied -> then filter is applied -> reset search
            var isFilterApplied = this.custom_get_cookie('asset_data', 'unsaved_view') === 'true',
                searchTerm = $(this.options.data_table_search).val(),
                isSearchApplied = searchTerm && searchTerm.trim().length > 0,
                isFilterVisible = $(this.options.asset_filter_pane).is(':visible'),
                filterName = this.custom_get_cookie('asset_data', 'filter_name');
            if (this.options.SEARCH_SUPPORTED_VIEWS.includes(filterName) && !isFilterApplied) {
                if(filterName === 'trash') {
                    // filter not supported for trash view
                    return;
                }
                // if default view, clear search/ toggle filter
                if(this.options.queryType === 'filter' && isSearchApplied) {
                    // on filter, reset search
                    this.options.oTable.fnFilter('');
                }
            } else {
                $(this.options.asset_view_search).css("visibility", "hidden");
            }
        },
        hideOptions: function() {
            $(this.options.bulk_update_btn+','+this.options.bulk_print_asset_tag + ',' + this.options.asset_more_options_btn + ',' + this.options.asset_move_btn).addClass("disabled");
            if ($('#delete').is(":visible"))
                $('#delete').addClass('disabled')
            else {
                $('#restore, #destroy').addClass('disabled');
                //$('#clear_trash').removeClass('disabled');
            }
        },
        showOptions: function() {
            $(this.options.bulk_update_btn+','+this.options.bulk_print_asset_tag + ',' + this.options.asset_more_options_btn + ',' + this.options.asset_move_btn).removeClass("disabled");
            if ($('#delete').is(":visible"))
                $('#delete').removeClass('disabled')
            else {
                $('#restore, #destroy').removeClass('disabled');
                //$('#clear_trash').addClass('disabled');
            }
        },
        clear_asset_filter: function(_reset_filter) {
            var _this = this;
            $(_this.options.ci_type_dropdown).data("dirty", false);
            if(_reset_filter) {
                _this.options.ci_type_id = null;
                $(_this.options.ci_type_dropdown).select2("val", 'all_assets');
                $("a[data-filter='all_assets']").addClass('active')
            }else{
                _this.options.ci_type_id = $(_this.options.view_list).find('#leftViewMenu .active').data('ci_type_id');
                $(_this.options.ci_type_dropdown).val(_this.options.ci_type_id).trigger('change.select2');
            }
            _this.resetItems();
            _this.toggle_unsaved_view(false);
            _this.reset_custom_cookies();
        },
        construct_filter_params: function(_payload) {
            var _filter_name = ""
            if (_payload) {
                jQuery.each(_payload, function(){
                    if(this.name == 'filter_name'){ _filter_name = this.value };
                })
            }
            var _this = this,
                custom_obj = {
                    name: 'filter_params',
                    value: {
                        filter_name: _this.options.is_unsaved ? "unsaved_view" : (_filter_name ? _filter_name : _this.options.filter_name),
                        wf_order: 'created_at',
                        wf_order_type: 'asc',
                        page: '1',
                        total_entries: '0',
                        unsaved_view: !!(_this.options.is_unsaved),
                        data_hash: []
                    }
                },
                cur_parent,
                cur_value,
                container,
                _condition,
                _operator,
                filter_fields = _this.options.filter_fields + ",.nested_field.filter_item";
            _this.options.filter_data_array = [];
            if (_this.options.is_custom_filter || _this.options.parse_all_fields)
                $(filter_fields).each(function(_i, _e) {
                    cur_parent = $(_e).parents('.ff_item');
                    cur_value = $(_e).val();
                    container = cur_parent.attr('container');
                    _condition = cur_parent.attr('condition');
                    _operator = cur_parent.attr('operator')
                    if (container == 'multi_select' || container == 'nested_field' )
                        cur_value = $(this).find('option:selected').map(function() {
                            return this.value.replace(/,/g, "$$$$$$");
                        }).get();
                    if (container == "numeric") {
                        _operator = cur_parent.find('select.number_operator').val();
                        cur_value = cur_parent.find('input.number_field').val() || 0;
                    }
                    if ((_condition == "created_at" || _condition == "updated_at" || _condition == "end_of_life" || (_condition.indexOf('datetime') != -1)) && cur_value == "set_date")
                        cur_value = cur_parent.find('.date_value').val();
                    if (container == "user")
                        cur_value = $('#requester_filter').val().toString() || '';
                    if (container == "custom_lookup")
                        cur_value = $('#'+cur_parent.attr('ff_name')+'_filter').val().toString() || '';
                    if (container == "products")
                        cur_value = $('#'+cur_parent.attr('ff_name')+'_filter').val().toString() || '';
                    if (container == "vendors")
                        cur_value = $('#vendors_search_filter').val().toString() || '';
                    if (container == "department")
                        cur_value = $('#department_filter').val().toString() || '';
                    if (_condition == 'workspace_id'){
                        cur_value = $('#workspace_id').val();
                        if(cur_value == _this.options.GLOBAL_WORKSPACE_ID) { return true; }
                    }
                    cur_value = cur_value ? cur_value.toString() : "";
                    if (cur_parent.hasClass('show') && cur_value && cur_value != "any_time")
                        _this.options.filter_data_array.push({
                            condition: _condition,
                            operator: _operator,
                            ff_name: cur_parent.attr('ff_name'),
                            value: cur_value.toString()
                        })

                });
            custom_obj.value.data_hash = _this.options.filter_data_array;
            if (_payload) {
                custom_obj.value = ItilUtil.protoJSONStringify(custom_obj.value);
                _payload.push(custom_obj);
                return _payload;
            }
        },
        init_filter_fields: function() {
            var assetConvertButton = jQuery('#asset-convert-btns');
            var assetMoveButton = jQuery('#asset-move-btn');
            $(assetConvertButton).on('click', function() {
                $(assetConvertButton).toggleClass('open');
            });
            $(assetMoveButton).on('click', function() {
                var moveAssetModal = new sideModal();
                moveAssetModal.initialize('move-assets-modal');
                $(assetMoveButton).removeClass('open');
            });
            var _this = this,
                current_select,
                number_field,
                operator,
                number_val;
            $(".date_value").unbind('keypress keyup keydown');
            $(".date_value").off('clickdate');
            $('.date_value').off("show");
            $(".date_value_container").hide();
            $(".number_operator").each(function(ind, item) {
                number_field = $(item).next(".cost_value_field").find('input');
                operator = $(item).data('selected-operator');
                number_val = $(item).data('selected-value');
                if (number_val) {
                    $(item).val(operator).trigger('change.select2');
                    number_field.val(number_val)
                }
            });
            $(".date_value").each(function(index, item) {
                current_select = $(this).parents("div.filter_item").find('select');
                if (current_select.data("selectedValue") != "-1" && current_select.data("selectedValue").toString().split("-").length == 2) {
                    $(this).val(current_select.data("selectedValue"));
                    current_select.val("set_date").trigger('change.select2');
                    $(this).parents('.date_value_container').show();
                }
            });
            $(".date_value").each(function(index, item) {
                if ($(item).val() == "") {
                    // daterangepicker expects dates in default eng format
                    if(window.hasUpdatedPlugins){
                        value = moment().locale('en').subtract(1, 'month').format(_this.options.ACCOUNT_FORMAT) + " - " + moment().locale('en').subtract(1, 'day').format(_this.options.ACCOUNT_FORMAT);
                    } else {
                        value = moment().lang('en').subtract(1, 'month').format(_this.options.ACCOUNT_FORMAT) + " - " + moment().lang('en').subtract(1, 'day').format(_this.options.ACCOUNT_FORMAT);
                    }
                    $(item).val(value);
                } else {
                    // daterangepicker expects dates in default eng format
                    startDate = new Date($(item).val().split("-")[0]);
                    endDate = new Date($(item).val().split("-")[1]);
                    if(window.hasUpdatedPlugins){
                        value = moment(startDate).locale('en').format(_this.options.ACCOUNT_FORMAT) + " - " + moment(endDate).locale('en').format(_this.options.ACCOUNT_FORMAT);
                    } else {
                        value = moment(startDate).lang('en').format(_this.options.ACCOUNT_FORMAT) + " - " + moment(endDate).lang('en').format(_this.options.ACCOUNT_FORMAT);
                    }
                    $(item).val(value);
                }
            });
            $('.date_value').each(function(index, item) {
                var options = {
                    ranges: {},
                    startDate: new Date($(item).val().split("-")[0]),
                    endDate: new Date($(item).val().split("-")[1]),
                    minDate: Date.parse('1/1/2010'),
                    format: _this.options.ACCOUNT_FORMAT
                };
                if (item.id == "created_date_range")
                    options['maxDate'] = new Date();
                $(item).bootstrapDaterangepicker(options);
            });

            $(".date_value").on("clickdate", function() {
                _this.options.is_custom_filter = true;
                _this.toggle_unsaved_view(true);
                _this.options.oTable.fnDraw();
            });
            $(".date_value").bind('keypress keyup keydown', function(ev) {
                ev.preventDefault();
                return false;
            });
            $('.date_value').on("show", function() {
                $(".ranges .active").click();
            });
            $(".range_inputs").hide();
            $(".ranges").hide();
        },
        fetch_filter_fields: function(_id, _load, extra_params) {
            var _this = this;
            $(_this.options.loading_div).show();
            $(_this.options.type_fields_container).hide();
            $("#more").hide();
            $("#save_filter_option,#save_as_filter_option").attr("disabled", true)
            $("#reset_asset_filter").css("pointer-events", "none");
            $(_this.options.ci_type_dropdown).select2('disable', true);
            var payload = {};
            if (_id) payload.ci_type_id = _id;
            _load = _load || false;
            if ((_this.options.is_unsaved == "true") || (_this.options.is_unsaved)) payload.unsaved = true;
            $.extend(payload, extra_params);
            $.ajax({
                url: "/cmdb/items/load_filter_options",
                data: payload,
                type: "GET",
                success: function() {
                    if (_load) _this.options.oTable.fnDraw();
                    _this.init_filter_fields();
                    $(_this.options.loading_div).hide();
                    $(_this.options.type_fields_container).show();
                    $("#more").show();
                    $("#save_filter_option,#save_as_filter_option").attr("disabled", false)
                    $("#reset_asset_filter").css("pointer-events", "auto");
                    $(_this.options.ci_type_dropdown).select2('enable', true);
                    _this.toggleExportButton();
                }
            });
        },
        toggle_unsaved_view: function(_flag) {
            var _this = this,
            is_manageable = $(_this.options.asset_list_view + ".active").data('is_manageable');

            _this.options.is_unsaved = _flag;
            _this.options.is_custom_filter = _flag;

            $(_this.options.unsaved_label_dom).toggle(_flag).toggleClass("unsaved", _flag);
            $(_this.options.active_view_selected).toggleClass("unsaved", _flag);
            $(_this.options.cancel_asset_filter +","+ _this.options.save_as_filter_option).toggleClass("hide", !_flag);
            $(_this.options.view_list).toggleClass("disable-hover", _flag);

            // checks if the view is editable or deletable by the agent based on the permission 
            if(is_manageable) {
                $(_this.options.save_filter_option).toggleClass("hide", !_flag);
                $(this.options.edit_filter_option +","+ this.options.delete_filter_btn).toggle(!_flag);
            } else {
                $(_this.options.save_filter_option).addClass("hide");

            }
            _this.rearragne_view_manage_links();  
        },
        rearragne_view_manage_links: function(){
            // arrange the 'save as' and ''discard changes' options, like in other modules, by checking the visibility of 'save' option. (order is 'save','discard','save as' - when 'save' is visible and 'save-as','discard' - when save is not visible to the agent)
            if($(this.options.save_filter_option).hasClass("hide") && $(this.options.cancel_asset_filter).next(this.options.save_as_filter_option).length !== 0) {
                $(this.options.save_as_filter_option).remove().insertBefore($(this.options.cancel_asset_filter));
            }
            else if(!$(this.options.save_filter_option).hasClass("hide") && $(this.options.save_as_filter_option).next(this.options.cancel_asset_filter).length !== 0){
                $(this.options.save_as_filter_option).remove().insertAfter($(this.options.cancel_asset_filter));
            }
        },
        manage_view: function() {
            // based on the agent's visibility toggle the edit/delete button 
            var is_manageable = $(this.options.asset_list_view + ".active").data('is_manageable');
            if (is_manageable || this.options.current_view_visibility == '3') {
                $(this.options.edit_filter_option +","+ this.options.delete_filter_btn).show();
            }
            else if (!this.options.current_view_visibility || this.options.current_view_visibility == '1') {
                $(this.options.edit_filter_option +","+ this.options.delete_filter_btn).hide();
            }
        },
        save_update_filter: function(filter_name, data_hash, _visibility, is_edit, save_filter) {
            var _this = this,
                data = {
                    filter_id: _this.custom_get_cookie("asset_data", "filter_name"),
                    filter_name: filter_name,
                    data_hash: data_hash.fs_toJSON(),
                    ci_type_id: (_this.custom_get_cookie("asset_data", "ci_type_id")) || undefined,
                    wf_model: _this.options.FILTER_MODEL_NAME,
                    wf_order: _this.options.filter_wf_order_option,
                    wf_order_type: _this.options.filter_wf_order_type,
                    visibility: {
                        visibility: _visibility,
                    },
                    unsaved: !!(_this.options.is_unsaved),
                    is_custom_column: String(_this.custom_get_cookie("asset_data", "is_custom_column") == "true"),
                    ci_type_changed: String(_this.custom_get_cookie("asset_data", "ci_type_changed") == "true") 
                },
                dom_text;
            if (save_filter) data['edit_form'] = true;
            if (is_edit) data['id'] = $(_this.options.asset_list_view + ".active").data("filter");
            $.ajax({
                url: _this.options.filter_save_url,
                type: "POST",
                data: data
            })
            .done(function(msg) {
                $("#filter_save_dialog").modal('hide');
                _this.resetItems();
                dom_text = $(_this.options.asset_list_view + ".active").text().trim();
                $(_this.options.view_label_dom).find('a#active_filter').attr('data-original-title','').text(dom_text);
                $(_this.options.save_filter_form).removeClass('disabled');
                $("html, body").stop().animate({ scrollTop: 0 }, '1500', 'swing');
            })
            .always(function(){
                _this.post_modify();
                _this.reset_custom_cookies();
            });
        },
        manage_filter_list: function() {
            $(this.options.view_list).readmore({
                selector: this.options.view_list,
                collapsedHeight: 190,
                moreLink: '<a href="javascript:void(0)">More</a>',
                lessLink: 'false'
            });
        },
        post_modify: function() {
            var _this = this;
            _this.options.is_unsaved = false;
            _this.options.is_custom_filter = false;
            _this.options.is_edit = false;
            _this.toggle_unsaved_view(false);
            _this.manage_view();
            _this.options.ci_type_id = $(_this.options.view_list).find(".asset_list_view.active").data("ci_type_id")
            $(_this.options.ci_type_dropdown).data("dirty", false);
            $(_this.options.edit_filter_option).data('is_pop_up', false);
            $(_this.options.column_customizer_cont).removeClass("disabled");
        },
        toggle_save_and_refresh: function() {
            var _this = asset_view;
            _this.toggle_unsaved_view(true);
            _this.custom_set_cookie("asset_data", "unsaved_view", "true");
            _this.options.oTable.fnDraw();
        },
        check_selected_options: function() {
            var _this = this,
                is_checked,
                _fields,
                _checkbox,
                _val;
            if (!$(_this.options.bulk_edit_form).valid()) {
                var errorLabel = $("#bulk_update_config_items label[class='error'][style!='display: none;']").first().parents(".row-fluid");
                $("#bulk_update_config_items").scrollTop(0);
                $("#bulk_update_config_items").stop().animate({
                    scrollTop: errorLabel.offset().top - 100
                }, 500);
                return false;
            }
            if (!$(_this.options.bulk_edit_checkbox + ":checked").length) {
                $("#bulk-cancel").trigger("click");
                return false;
            }
            $(_this.options.bulk_edit_checkbox).each(function(_i, _e) {
                _checkbox = $(this);
                is_checked = _checkbox.prop("checked");
                _fields = _checkbox.parents(".span6").find("select.field,input.field");
                $(_fields).each(function(_i, _e) {
                    if (!is_checked) {
                        $(_e).attr('disabled', true);
                        _checkbox.attr('disabled', true);
                    }
                    if (is_checked) {
                        $(_e).removeAttr('disabled');
                        _checkbox.removeAttr('disabled');
                    }
                })
            });
            $("#cmdb_config_item_ids").val(_this.checkedItems().join(","));

            if ($("select.warranty_validity").parents(".span6").find(".update-check-for-fields").prop("checked")) {
                var validity_yrs = +$("select.warranty_validity").val(),
                    validity_mths = +$("select.warranty_validity").parents(".span6").find("select.field.months").val(),
                    validity = (validity_yrs * 12) + (validity_mths);
                $("select.warranty_validity").parents(".span6").find("input.field[type='hidden']").val(validity);
            }

            if ($(_this.options.bulk_edit_ci_type).val()) {
                _val = $(_this.options.bulk_edit_ci_type).val();
                _val = $(_this.options.bulk_edit_ci_type).find("option[value='" + _val + "']").text().trim();
            }
            if ($(_this.options.bulk_edit_product_field).val()) {
                _val = $(_this.options.bulk_edit_product_field).val();
                _val = $(_this.options.bulk_edit_product_field).find("option[value='" + _val + "']").text().trim();

            }

            $("#bulk-update-load").removeClass("hide");
            $(_this.options.bulk_edit_form).trigger("submit");
        },
        init_bulk_edit: function() {
            var _this = this;
            $.validator.addMethod("bulk_required", function(value, element) {
                var _bool = true;
                if ($(element).parents(".span6").find("input.update-check-for-fields").prop("checked"))
                    if (!$(element).val())
                        _bool = false;
                return _bool;
            }, 'This field is required');
        },
        render_column_reorder: function(_name, is_filter, isCookieNotSet) {
            $("#rightCol .content").addClass("hide");
            var _this = this,
                _filter = _name || "all_assets",
                _target = "#column_customization_options .list_wrapper",
                chckBoxClass = ((_this.options.trash ? (_this.options.delete_ci_privilage) : (_this.options.delete_ci_privilage || _this.options.manage_ci_privilage || _this.options.view_ci_privilege)) ? '' : 'hide'),
                table_header = "<th><input id='select_all' type='checkbox' class='"+chckBoxClass+"'><label></label></th>",
                header_options = [{
                    "mData": "id"
                }],
                column_def = [{
                    aTargets: [0],
                    fnRender: function(aaData, id) {
                        window.mdataId = id;
                        return '<span><input type="checkbox" id="' + id + '" class="chkbox '+ chckBoxClass +'" /><label></label></span>';
                    },
                    sClass: 'obj-id',
                    sWidth: '30px',
                    bSortable: false
                }],
                cur_obj = {},
                column_items = "",
                sort_order = null,
                _count = 1,
                order_data = [];
            _filter += "&ci_type_id=" + _this.options.ci_type_id;
            _filter += "&is_custom_column=" + String(_this.custom_get_cookie("asset_data", "is_custom_column") == "true");
            _filter += "&ci_type_changed=" + String(_this.custom_get_cookie("asset_data", "ci_type_changed") == "true");
            _filter += "&unsaved=" + _this.options.is_unsaved;
            $("#rightCol #table_load_cont").removeClass("hide");
            if (_this.options.oTable)
                _this.options.oTable.fnDestroy();
            if (_name == "trash"){
                $(_this.options.column_customizer_cont).addClass("disabled"); 
                order_data = _this.options.DEFAULT_COLUMNS;
            }
            else
                $.ajax({
                    type: "GET",
                    url: _this.options.COLUMN_FILTER_URL + _filter,
                    dataType: 'json',
                    async: false,
                    success: function(_data) {
                        if(_data.hasOwnProperty('reset') && _data.reset) {
                            window.location.href = '/cmdb/items';
                        } else {
                            order_data = _data;
                            _this.toggleFilterOrSearch();
                            $(_this.options.ci_type_dropdown).val(_this.options.ci_type_id).trigger('change.select2');
                            _this.resetItems();
                            var _params = {
                                "preload_filter_fields": true,
                                "filter_name": _name
                            };
                            $(_this.options.ci_type_dropdown).data("dirty", false);
                            _this.fetch_filter_fields(_this.options.ci_type_id, false, _params);
                        }
                    }
                });
            if (order_data.length) {
                $.each(order_data, function(_i, _e) {
                    column_items += "<div data-ellipsis='true' class='line-item " + (_e.name == 'name' ? "hide" : "") + "'><i class='ficon-rearrange'></i><input class='" + (_e.name != "name" ? "vis_col " : "") + "' type='checkbox' value='" + _e.name + "'" + (_e.selected ? "checked " : "") + "><label>" + _e.label + "</label></div>";
                    if (_e.selected) {
                        if (_e.sort_type) {
                            sort_order = [
                                []
                            ];
                            sort_order[0].push(_count);
                            sort_order[0].push(_e.sort_type);
                        }
                        table_header += "<th data-ellipsis='true' title='" + _e.label + "' data-col-name='" + _e.name + "'>" + _e.label + "</th>";

                        header_options.push({
                            "mData": _e.name
                        });
                        var col_name = _e.name.indexOf(_this.options.hardware_ci_type_id) !== -1 ? _e.name.replace('_'+_this.options.hardware_ci_type_id, '') : _e.name;
                        col_name = col_name.indexOf(_this.options.consumable_ci_type_id) !== -1 ? col_name.replace('_'+_this.options.consumable_ci_type_id, '') : col_name;
                        if (col_name == "name")
                            column_def.push({
                                aTargets: [_count],
                                sWidth: "250px",
                                fnRender: function(aaData, name) {
                                    return '<div title="' + ItilUtil.escapeSpecialChars(name) + '"><a href="/cmdb/items/' + window.mdataId + '">' + ItilUtil.escapeSpecialChars(name) + '</a></div>';
                                }
                            });
                        else if (_this.options.isMultiWsMode && col_name == 'workspace'){
                            column_def.push({
                                aTargets: [_count],
                                sWidth: "250px",
                                bSortable: false,
                                fnRender: function(aaData) {
                                    var workspaceLogoArgs = JSON.parse(aaData['aData']['workspace']);
                                    workspaceLogoArgs['logo_cls'] = 'small-drop';
                                    return HBSUtils.getPartials("workspace")["_logo"](workspaceLogoArgs);
                                }
                            });
                        }
                        else if (col_name === 'sources') {
                            column_def.push({
                                aTargets: [_count],
                                sWidth: '230px',
                                bSortable: false,
                                fnRender: function(aaData, colData) {
                                    if(!colData || colData === '--') return '--';
                                    var sources = colData.split(',');
                                    if(sources.length) {
                                        var sourcesWithEllipsis;
                                        if(sources.length > _this.options.MAX_SOURCES_DISPLAY_COUNT) {
                                            sourcesWithEllipsis = $('<span/>')
                                                .attr('class', 'table-inline-pill tooltip')
                                                .text('+' + sources.slice(_this.options.MAX_SOURCES_DISPLAY_COUNT).length)
                                                .attr('title', sources.slice(_this.options.MAX_SOURCES_DISPLAY_COUNT).map(function(source) {
                                                    return '<div>' + source.trim() + '</div>' 
                                                }).join(' '))
                                        }
                                        return (sources.slice(0, _this.options.MAX_SOURCES_DISPLAY_COUNT).map(function(source) {
                                            return source ? ('<span class="table-inline-pill">' + source.trim() + '</span>') : '';
                                        }).join(' ')) + (sourcesWithEllipsis ? sourcesWithEllipsis[0].outerHTML : '');
                                    }
                                }
                            });
                        }
                        else if (_this.options.ASSOCIATED_ENTITIES_URL[col_name]){
                            column_def.push({
                                aTargets: [_count],
                                sWidth: '150px',
                                fnRender: function(aaData, name) {
                                    var content;
                                    if(Array.isArray(name)){
                                        var id = name[0];
                                        var field_value = name[1];
                                        var entity_link = _this.options.ASSOCIATED_ENTITIES_URL[col_name] + id;
                                        var $div = $('<div/>').attr({ title: ItilUtil.unEscapeSpecialChars(field_value) });
                                        var $a = $('<a/>').attr({ target: '_blank', href: entity_link })
                                                          .text(ItilUtil.unEscapeSpecialChars(field_value));
                                        if(["used_by", "agent_name", "created_user_name", "last_updated_user_name"].indexOf(col_name) !== -1 && _this.options.view_contact_privilege) {
                                            $a.attr({
                                                'rel': "contact-hover",
                                                'data-contact-id': id,
                                                'data-contact-url': '/itil/requesters/'+ id + '/hover_card',
                                                'class': 'username'
                                            });
                                        }
                                        content = $div.append($a)[0].outerHTML;
                                    }
                                    else {
                                        var field_value = ItilUtil.escapeSpecialChars(name);
                                        var $div = $('<div/>').attr({ title: field_value }).text(field_value);
                                        content = $div[0].outerHTML;
                                    }
                                    return content;
                                }
                            });
                        }
                        else {
                            var config = {
                                aTargets: [_count],
                                sWidth: '150px',
                                fnRender: function(aaData, name) {
                                    if(_e.field_type === 'default_asset_state') {
                                        var assetState = name ? name.split(' ').join('_').toLowerCase() : '';
                                        assetState = _this.options.data_lang.assetState[assetState] || name;
                                        return '<div title="' + ItilUtil.escapeSpecialChars(assetState) + '">' + ItilUtil.escapeSpecialChars(assetState) + '</div>';
                                    } else if(_e.field_type == "custom_dropdown" || _e.field_type == "nested_field") {
                                        return '<div title="' + ItilUtil.escapeSpecialChars(name) + '">' + ItilUtil.sanitizeHTML(name) + '</div>';
                                    } else {
                                        return '<div title="' + ItilUtil.escapeSpecialChars(name) + '">' + ItilUtil.escapeSpecialChars(name) + '</div>';
                                    }
                                }
                            };

                            if(_e.field_type === 'custom_lookup') {
                                config.bSortable = false;
                            }
                            column_def.push(config);
                        }
                        if (_e.nested_fields) {
                            $.each(_e.nested_fields, function(_ni, nest_item) {
                                _count++;
                                table_header += "<th data-ellipsis='true' title='" + nest_item.label + "' data-col-name='" + nest_item.name + "'>" + nest_item.label + "</th>";

                                header_options.push({
                                    "mData": nest_item.name
                                });
                                column_def.push({
                                    aTargets: [_count],
                                    sWidth: '150px',
                                    fnRender: function(aaData, name) {
                                      return '<div data-ellipsis="true" title="' + ItilUtil.escapeSpecialChars(name) + '">' + ItilUtil.sanitizeHTML(name) + '</div>'
                                    }
                                });
                            });
                        }
                        _count++;
                    }
                });
                $(_this.options.data_table).find("thead tr").empty().append(table_header);
                sort_order = sort_order || [
                    ["0", "desc"]
                ];
                $(_target).empty().append(column_items);
                ItilUtil.handleEllipsis();
                is_filter = is_filter || false;
                _this.check_column_limit();
                _this.initDataTable(_name, header_options, column_def, sort_order, is_filter, isCookieNotSet);
            }
        },
        check_column_limit: function() {
            var _checkbox = $("#column_customization_options input[type='checkbox']"),
                _this = this;
            if (_checkbox.filter(".vis_col:checked").length >= _this.options.MAXIMUM_COLUMN_LIMIT)
                _checkbox.filter(":not(:checked)").attr("disabled", true);
            else
                _checkbox.filter(":not(:checked)").attr("disabled", false);
        },

        // this closes the hierarchy modal
        close_hierarchy_modal: function(cb) {
            var _this = this;
            var direc = _this.options.isRTL ? "left" : "right";  
            $(_this.options.asset_hierarchy_container).hide('slide',{direction: direc}, 250,function(){
                $(_this.options.asset_filter_container).show();
                $(this).hide();
                cb && cb();
            });
            
        },
        custom_get_cookie: function(cookie_key, obj_key) {
            return getCookie(cookie_key) && JSON.parse(getCookie(cookie_key))[obj_key]
        },
        custom_set_cookie: function(cookie_key, obj_key, value) {
            var cookie_data = (getCookie(cookie_key) && JSON.parse(getCookie(cookie_key))) || {}
            cookie_data[obj_key] = value 
            setCookie(cookie_key, ItilUtil.protoJSONStringify(cookie_data))
        },
        reset_custom_cookies :function(){
            this.custom_set_cookie("asset_data", "unsaved_view", "false");
            this.custom_set_cookie("asset_data", "ci_type_changed", "false");
            this.custom_set_cookie("asset_data", "is_custom_column", "false");
        },
        handle_view_name_selection :function(filter_name){
            $(this.options.asset_list_view + '.active').removeClass('active');
            var filterSelector = $(this.options.asset_list_view + '[data-filter=' + filter_name + ']');
            filterSelector.addClass('active');
            $(this.options.active_view_selected).attr('data-filter', filter_name).text(filterSelector.text());
        },
        attachEventHandlers: function() {
            var _this = this,
                _checkbox,
                o_p = 0,
                ss_top = 0,
                ss_height = 0,
                ss_sheight = 0;
            $(document).ready(function() {
                window.sticky = new SetupSticky();
                _this.options.ACCOUNT_FORMAT = getDateFormat("filter_format");
                _this.initJSTree();
                $(_this.options.view_list).find("a:eq(0)").addClass("active");
                $(_this.options.slider_btn).invokeitilslide({ cookieName: "cmdb-filter-closed" });
                _this.init_filter_fields();
                ItilUtil.handleEllipsis();
                _this.manage_filter_list();
                if (window.location.hash) {
                    setTimeout(function() {
                        var hash = window.location.hash.substr(1);
                        _this.select_node_in_tree(DOMPurify.sanitize(hash));
                    }, 500)
                } else {
                    var _filter_name = _this.custom_get_cookie("asset_data", "filter_name");
                    var _ci_type_id = _this.custom_get_cookie("asset_data", "ci_type_id");
                    _this.options.is_unsaved = (_this.custom_get_cookie("asset_data", "unsaved_view") == "true");
                    var cur_filter_name = $(_this.options.asset_list_view + '.active').data('filter');
                    
                    if (_filter_name != cur_filter_name)  _this.handle_view_name_selection(_filter_name);

                    if (_filter_name == undefined) {
                        _filter_name = _this.options.filter_name || "all_assets";
                    }
                    // on page load - if the selected view was trash, hide the filter form
                    $(_this.options.filter_form).toggleClass("hide", (_filter_name == "trash"));

                    if (_ci_type_id != undefined) {
                        _this.options.ci_type_id = _ci_type_id
                    }
                    _this.render_column_reorder(_filter_name, (_filter_name == "all_assets"), true);

                }
                $("#column_customization_options .list_wrapper").disableSelection().sortable({
                    placeholder: "ui-state-highlight",
                    containment: 'parent',
                    scroll: true,
                    tolerance: "pointer",
                    items: "div.line-item:not(.disabled)",
                    sort: function(event, ui) {
                        ss_top = $("#column_customization_options .list_wrapper").scrollTop();
                        ss_height = $("#column_customization_options .list_wrapper").height();
                        ss_sheight = $("#column_customization_options .list_wrapper")[0].scrollHeight;
                        if (o_p < ui.position.top && ss_sheight >= ss_top + ss_height)
                            $("#column_customization_options .list_wrapper").scrollTop(ss_top + 2);
                        else if (o_p > ui.position.top && ss_top > 0)
                            $("#column_customization_options .list_wrapper").scrollTop(ss_top - 2);
                        o_p = ui.position.top;
                    }
                });
            });

            // opens the hierarchy modal
            $(document).off('click.asset_hierarchy', '#asset_hierarchy').on('click.asset_hierarchy', '#asset_hierarchy', function(e) {
                var direc = _this.options.isRTL ? "left" : "right";  
                $(_this.options.asset_filter_container).hide();
                $(_this.options.asset_hierarchy_container).show('slide',{direction: direc}, 250,function(){
                    $(this).show();
                });
                $("#cmdb_tree_struct").addClass('active');
            });

            $(document).on('click.close_hierarchy_modal', '.asset_hierarchy_container #close_hierarchy', function() {
                _this.close_hierarchy_modal();
            });

            $(document).on('click.asset_list_view', _this.options.asset_list_view +","+ _this.options.assets_quick_view, function() {
                var _filter = $(this).data("filter");
                var _isCITypeDisabled = $(this).data("ci_type_disabled");
                var _isManageable = $(this).data("is_manageable");

                if(_isCITypeDisabled == undefined){
                    $(_this.options.view_list).find("a").removeClass('active');
                    $(this).addClass('active');
                    _this.options.filter_name = _filter;
                    $("#rightCol .content").addClass("hide");
                    $("#rightCol #table_load_cont").removeClass("hide");
                    if (_this.options.filter_name == "my_department")
                        $("#department-container").removeClass("hide");
                    else
                        $("#department-container").addClass("hide");

                    // if selected view is trash, hide the filter form
                    $(_this.options.filter_form).toggleClass("hide", (_filter == "trash"))

                    _this.options.current_tree_value = null;
                    $("#asset_filter a[data-target='asset_filter']").removeClass('disabled');
                    _this.options.ci_type_id = $(this).data('ci_type_id');
                    var name = $(this).text().trim();
                    _this.options.current_view_label = name;
                    _this.options.current_view_visibility = $(this).data("visibility");
                    $('#ci_new_btn').attr('href', _this.options.cmdb_new_path);
                    if (_this.options.ci_type_id)
                        $(_this.options.bulk_update_btn).attr('href', _this.options.update_fields_form_path + "?ci_type_id=" + _this.options.ci_type_id).show();
                    else
                        $(_this.options.bulk_update_btn).attr('href', _this.options.update_fields_form_path).show();
                    jQuery('#ci_import_btn').removeAttr('data-ci_type_id_import');
                    $('#export_cis').attr('href', "/ci_export/configure_export/ci");
                    $("#delete, .import, .add_new, #export_cis").removeClass("hide");
                    $("#restore, #destroy, #clear_trash").addClass("hide");
                    _this.resetItems();
                    _this.manage_view();
                    $(_this.options.view_label_dom).find('a#active_filter').attr('data-original-title','').text(name);
                    $(_this.options.column_customizer_cont).removeClass("disabled");
                    setTimeout(function() {
                        _this.render_column_reorder(_filter , (_filter == "all_assets"));
                    }, 0);
                    _this.toggle_unsaved_view(false);
                    _this.reset_custom_cookies();
                }
                else if(_isCITypeDisabled){
                    if(_isManageable){
                        var confirm_msg = _this.options.data_lang.delete_confirm_msg_for_disabledCI_with_permissions;
                        if (confirm(confirm_msg)) {
                            $.ajax({
                                url: "/wf/asset_filter/delete_filter",
                                type: "POST",
                                data: {
                                    "id": _filter
                                },
                                success: function(msg) {
                                    $("a[data-filter='all_assets']").trigger('click');
                                }
                            });
                        }
                    }
                    else{
                        var citype_disabled_msg = _this.options.data_lang.delete_alert_msg_for_disabledCI_WO_permissions;
                        alert(citype_disabled_msg);
                    }
                }
            });
            $(document).on("click.delete_btn", _this.options.delete_btn, function() {
                var itemsToDel = _this.checkedItems();
                _this.assetsWorkspaceIds(itemsToDel, false, '-1');
            });

            $(document).on("click","#bulk_barcodes",function(){
                var default_label_width_inches = 2.5;
                var default_label_height_inches = 1;
                var default_space_between_labels = 5;
                var items_to_barcode = _this.checkedItems();
                var barcodes,layoutProps,_that = _this;
                $.ajax({
                    url: '/cmdb/barcode/bulk_barcodes',
                    data: {ids: items_to_barcode},
                    type: "POST",
                    datatype: "JSON",
                    success: function(result){
                        try {
                        layoutProps = result.barcode_data.layoutProps;                        
                        barcodes = result.barcode_data.barcodes;
                        $('#bulk_barcodes_section').html('');
                        //convert inches to pixels *96
                        if(layoutProps != null){
                            layoutProps.label_width = parseFloat(layoutProps.label_width) * 96;
                            layoutProps.label_height = parseFloat(layoutProps.label_height) * 96;  
                            if(!layoutProps.ald_qrcode_values){
                              layoutProps.ald_qrcode_values ={};
                            }
                            //convert mm to pixels *3.8
                            layoutProps.space_between_labels = $.isNumeric(layoutProps.space_between_labels)? parseFloat(layoutProps.space_between_labels) * 3.8 : 0;      
                            layoutProps.labels_per_row = $.isNumeric(layoutProps.labels_per_row)? layoutProps.labels_per_row : 1;      
                            $('#bulk_barcodes_section').html('<style> .barcode_label_wrapper{height:'+layoutProps.label_height+'px;  width:'+layoutProps.label_width+'px; margin-bottom:'+layoutProps.space_between_labels+'px; margin-right:'+layoutProps.space_between_labels+'px;} #bulk_barcodes_section{ width:'+(layoutProps.label_width + layoutProps.space_between_labels )*layoutProps.labels_per_row+'px;} .label_barcode{ top:'+layoutProps.ald_barcode_values.y+'px; left:'+layoutProps.ald_barcode_values.x+'px; width:'+layoutProps.ald_barcode_values.W+'px; height:'+layoutProps.ald_barcode_values.H+'px; } .label_qrcode{ top:'+layoutProps.ald_qrcode_values.y+'px; left:'+layoutProps.ald_qrcode_values.x+'px; width:'+layoutProps.ald_qrcode_values.W+'px; height:'+layoutProps.ald_qrcode_values.H+'px; } .label_txt{ top:'+layoutProps.ald_text_values.y+'px; left:'+layoutProps.ald_text_values.x+'px; width:'+layoutProps.ald_text_values.W+'px; height:'+layoutProps.ald_text_values.H+'px;} .label_img{ top:'+layoutProps.ald_image_values.y+'px; left:'+layoutProps.ald_image_values.x+'px; width:'+layoutProps.ald_image_values.W+'px; height:'+layoutProps.ald_image_values.H+'px; } </style>');
                        }else{
                            layoutProps = {};
                            //Default width and height for barcode label
                            layoutProps.label_width = default_label_width_inches * 96;
                            layoutProps.label_height = default_label_height_inches * 96;
                            layoutProps.space_between_labels =  default_space_between_labels * 3.8; 
                            $('#bulk_barcodes_section').html('<style> .barcode_label_wrapper{height:'+layoutProps.label_height+'px;  width:'+layoutProps.label_width+'px; margin-bottom:'+layoutProps.space_between_labels+'; margin-right:'+layoutProps.space_between_labels+';} #bulk_barcodes_section{ width:'+layoutProps.label_width+'px;} </style>');     
                        }
                        var noAssetTagError = false, validLabelsGenerated = 0;
                        for(var j=0;j<barcodes.length;j++){        
                            if(barcodes[j]['image_url'] != '' && barcodes[j].success){
                                var template =  $('<div/>', {
                                    class: 'barcode_label_wrapper'
                                })
                                
                                if(!!layoutProps.ald_barcode_values){
                                    tempElem = '<figure class="label_barcode"><img class="barcode_image" src="'+barcodes[j]['image_url']+'"/></figure>';
                                    template .append(tempElem);
                                }

                                if(!!layoutProps.ald_qrcode_values && !jQuery.isEmptyObject(layoutProps.ald_qrcode_values)){
                                  tempElem = '<figure class="label_qrcode"><img class="qrcode_image" src="'+barcodes[j]['image_url']+'"/></figure>';
                                  template .append(tempElem);
                              }


                                if(!!layoutProps.ald_image_values){
                                    tempElem = $('<img class="label_img">');
                                    tempElem.attr('src', window.location.origin +"/inline/attachment?token="+layoutProps.ald_image_values.image_token);    
                                    template .append(tempElem);                        
                                }

                                if(!!layoutProps.ald_text_values){
                                    tempElem = $('<span />').attr('class', 'label_txt').html(barcodes[j].txt_val.replace(/</g, "&lt;").replace(/>/g, "&gt;"));
                                    template .append(tempElem);
                                }

                                if(!result.barcode_data.layoutProps){
                                    template .append('<figure class="label_barcode"><img class="barcode_image" src="'+barcodes[j]['image_url']+'"/></figure>');
                                    tempElem = $('<span />').attr('class', 'label_txt barcode_lbl').html(barcodes[j].asset_value);
                                    template .append(tempElem);
                                }
                                $('#bulk_barcodes_section').append(template);
                                validLabelsGenerated  +=1;
                            }else{
                                //Show error message : Few assets selected does not have Asset Tag
                                noAssetTagError = true;
                            }
                        }
                        if(validLabelsGenerated > 0 ){
                            var barcode_print_page = window.open();
                            if(!barcode_print_page || barcode_print_page.closed || typeof barcode_print_page.closed=='undefined') 
                            { 
                                ItilUtil.showToastr(_that.options.data_lang.allow_popups,"warning");                                  
                            }else{
                                jQuery(barcode_print_page.document.body).html(jQuery("#barcodes_bulk_body").html());
                                barcode_print_page.document.body.style.background = "#333";
                                barcode_print_page.document.title = _that.options.data_lang.bulk_barcodes;
                            }
                        }else if(noAssetTagError){
                            ItilUtil.showToastr(_that.options.data_lang.barcode_no_asset_tag_error,"error");  
                        }
                        }
                        catch(e){
                            ItilUtil.showToastr(_that.options.data_lang.barcode_unexpected_error,"error");  
                        }
                    },
                    error: function(){
                        ItilUtil.showToastr(_that.options.data_lang.barcode_unexpected_error,"error");
                    }
                });
            });

            $(document).on("click.restore_btn", _this.options.restore_btn, function() {
                var items_to_restore = _this.checkedItems(),
                    table_settings = _this.options.oTable.fnSettings(),
                    msg = '<p>' + _this.options.chk_boxes.length + " " + _this.options.data_lang.restore_label_cmdb + '</p>',
                    page,
                    restore_btn = $(this);
                if (table_settings._iDisplayLength == 0)
                    page = 1;
                else
                    page = table_settings._iDisplayStart / table_settings._iDisplayLength + 1;
                $.ajax({
                    url: '/cmdb/items/multiple/restore',
                    data: { '_method': 'put', ids: items_to_restore, page: page },
                    type: "POST",
                    datatype: "JSON",
                    beforeSend: function(){
                        restore_btn.addClass("disabled")
                        .html('<img src="/images/animated/ajax-loader.gif" />');
                        $(_this.options.destroy_btn).addClass("disabled");
                    },
                    success: function(result) {
                        if (!result.success)
                            msg = '<p>' + result.message + '</p>';
                        _this.displayFlashNotice(msg);
                    },
                    complete: function(){
                        restore_btn.html(_this.options.data_lang.cmdb_restore);
                    }
                });
            });
            $(document).on("click.destroy_btn", _this.options.destroy_btn, function() {
                var items_to_destroy = _this.checkedItems(),
                    table_settings = _this.options.oTable.fnSettings(),
                    msg = '<p>' + _this.options.chk_boxes.length + ' ' + _this.options.data_lang.delete_forever_success_msg + '</p>',
                    page;
                if (table_settings._iDisplayLength == 0)
                    page = 1;
                else
                    page = table_settings._iDisplayStart / table_settings._iDisplayLength + 1;
                if (confirm(_this.options.data_lang.perm_delete_confirm))
                    $.ajax({
                        url: '/cmdb/items/multiple/delete_forever',
                        data: { '_method': 'put', ids: items_to_destroy, page: page },
                        type: "POST",
                        datatype: "JSON",
                        success: function(result) {
                            _this.displayFlashNotice(msg);
                        }
                    });
            });
            $(document).on('click.clear_trash_btn', _this.options.clear_trash_btn, function(e) {
                e.preventDefault();
                var table_settings = _this.options.oTable.fnSettings(),
                    msg = '<p>' + _this.options.data_lang.cleared_trash_msg + '</p>',
                    page;
                if (table_settings._iDisplayLength == 0)
                    page = 1;
                else
                    page = table_settings._iDisplayStart / table_settings._iDisplayLength + 1;
                if (table_settings._iRecordsTotal > 0 && confirm(_this.options.data_lang.clear_trash_confirm_msg))
                    $.ajax({
                        url: '/cmdb/items/multiple/clear_trash',
                        data: { '_method': 'put', page: page },
                        type: "POST",
                        datatype: "JSON",
                        success: function(result) {
                            _this.displayFlashNotice(msg);
                        }
                    });
            });
            $(document).on('keypress.data_table_search keyup.data_table_search', _this.options.data_table_search, function(e) {
                var search_length = $(this).val().length;
                if (search_length < 3 && search_length != 0)
                    _this.options.oTable.fnSettings().oPreviousSearch.sSearch = $(this).val();
                else {
                    var prev_srch = _this.options.oTable.fnSettings().oPreviousSearch.sSearch,
                        srch_str = $(this).val();
                    _this.options.queryType = 'search';
                    if (prev_srch != srch_str)
                        _this.options.oTable.fnFilter(srch_str);
                }
            });
             $(document).on("keypress.enter_save_as_submit", "#filter_save_dialog-content form input#filter_name", function(e) {
                if(e.which === 13) {
                    $(_this.options.save_filter_form).trigger('click');
                    return false;
                }
            })
            $(document).on("click.custom_more", '#more *', function() {
                $(_this.options.condition_dropdown).select2({
                    minimumResultsForSearch: 5
                });
                $(_this.options.condition_dropdown).prev(".select2-container").removeClass('hide').show();
                $(_this.options.condition_dropdown).select2('open');
            });
            $(document).on("change.custom_change", _this.options.condition_dropdown, function(event) {
                var len = $('.ff_item.show').length;
                var target = $($('.ff_item.show')[len - 1]);
                var condition_id = $(this).val();
                if (len == 0) {
                    target = $('#type_fields_container #more_options').prev(".select2-container");
                    target.before($("[condition='" + condition_id + "']"));
                    target.prev().addClass('show').removeClass('hide');
                    target.prev().find('div:first').show();
                } else {
                    target.after($("[condition='" + condition_id + "']"));
                    target.next().addClass('show').removeClass('hide');
                    target.next().find('div:first').show();
                }
                $("[condition='" + condition_id + "']").find('.select2').select2('open');
                if (condition_id == "created_at" || (condition_id.indexOf("datetime") != -1))
                    $('[condition="' + condition_id + '"]').find('.date_value_container').hide();
                $(this).find('option:selected').remove();
                $(this).select2("val", "");
                $(_this.options.condition_dropdown).prev(".select2-container").hide();
                if ($(this).find('option').length == 1) {
                    $(_this.options.condition_dropdown).prev(".select2-container").hide();
                    $('#more').hide();
                }
            });
            $(document).on('click.cancel_asset_filter', _this.options.cancel_asset_filter, function() {
                _this.clear_asset_filter(false);
                setTimeout(function() {
                    var filterName = _this.custom_get_cookie("asset_data", "filter_name");
                    _this.render_column_reorder(filterName || _this.options.filter_name , filterName === _this.options.DEFAULT_ASSET_VIEW);
                }, 0)
            });
            $(document).on('click.reset_asset_filter', _this.options.reset_asset_filter, function() {
                _this.clear_asset_filter(true);
                _this.render_column_reorder("all_assets" , true);
                event.stopPropagation();
            });
            $(document).on("keyup.numeric", _this.options.numeric_field, function(e) {
                $(this).val($(this).val().replace(/[^0-9\.]/g, '')).trigger('change');
                const isNumberValue = (event.which >= 48 && event.which <= 57) || (event.which >= 96 && event.which <= 105);
                if (event.which != 8 && ((event.which != 46 || $(this).val().indexOf('.') != -1) && (!isNumberValue)))
                    event.preventDefault();
                else {
                    if ($(this).val()) $(this).data('prev_val', $(this).val())
                    $(this).parent().prev('select').trigger('change');
                }
            });
            $(document).on('change.filter_fields', _this.options.filter_fields, function() {
                if (this.classList.contains('date_options')) {
                    if ($(this).val() == "set_date") {
                        $(this).next().show();
                        $(this).next().children().focus();
                    } else
                        $(this).next().hide();
                }
                if ($(this).hasClass("number_operator"))
                    if (!$(this).next(".cost_value_field").find("input").data('prev_val'))
                        return false;
                _this.options.queryType = 'filter';
                _this.toggle_unsaved_view(true);
                _this.custom_set_cookie("asset_data", "unsaved_view", "true");
                _this.options.oTable.fnFilter('');
                _this.options.oTable.fnDraw();
            });

            $(document).on("change.ci_type", _this.options.ci_type_dropdown, function() {
                _this.custom_set_cookie("asset_data", "is_custom_column", "false");
                _this.custom_set_cookie("asset_data", "ci_type_changed", "true");
                _this.options.ci_type_id = $(this).val();
                _this.options.current_tree_value = null;
                $(_this.options.bulk_update_btn).attr('href', _this.options.update_fields_form_path + "?ci_type_id=" + _this.options.ci_type_id);
                var filter_name = _this.custom_get_cookie("asset_data", "filter_name") || _this.options.DEFAULT_ASSET_VIEW;
                var _params = {
                    "preload_filter_fields": true,
                    "filter_name": filter_name,
                    "ci_type_change": _this.options.current_tree_value
                };
                $(this).data("dirty", true);
                _search = (_this.options.filter_data_array.length == 0 ? true : false);
                setTimeout(function() {
                    _this.render_column_reorder(filter_name, _search);
                }, 0)
                _this.toggle_unsaved_view(true);
                _this.custom_set_cookie("asset_data", "unsaved_view", "true");
                var new_ci_path = _this.options.cmdb_new_path
                if(_this.options.ci_type_id){
                    new_ci_path = new_ci_path + "?ci_type_id=" + _this.options.ci_type_id
                } 
                $('#ci_new_btn').attr('href', new_ci_path);
            });
            $(document).on("click.save_filter", _this.options.save_as_filter_option, function() {
                $("#filter_name").val(_this.options.data_lang.view_copy_prefix + " " + $(_this.options.view_label_dom).find('a#active_filter').text().trim());
                $("#visibility_3").trigger('click');
                _this.setSaveFilterWsInfo();
                $("#save_trigger").attr('title', _this.options.data_lang.save_as_label).trigger('click');
                _this.options.is_custom_filter = true;
                _this.options.filter_save_url = "/wf/asset_filter/save_filter";
            });
            $(document).on("click.edit_filter", _this.options.edit_filter_option, function() {
                $("#filter_name").val($(_this.options.view_label_dom).find('a#active_filter').text().trim());
                _this.options.is_edit = true;
                $("#visibility_" + _this.options.current_view_visibility).trigger('click');
                _this.setSaveFilterWsInfo();
                $(this).data("is_pop_up", true);
                $("#save_trigger").attr('title', "Edit").trigger('click');
                _this.options.filter_save_url = "/wf/asset_filter/update_filter";
            });
            $(document).off("click", _this.options.save_filter_option).on("click", _this.options.save_filter_option, function() {
                _this.options.is_edit = true;
                _this.options.is_custom_filter = true;
                _this.options.filter_save_url = "/wf/asset_filter/update_filter";
                _this.construct_filter_params();
                var data_hash = _this.options.filter_data_array;
                _this.save_update_filter($(_this.options.view_label_dom).find('a#active_filter').text().trim(), data_hash, _this.options.current_view_visibility, _this.options.is_edit);
            });
            $(document).on("click.delete_filter", _this.options.delete_filter_btn, function() {
                var confirm_msg = _this.options.data_lang.delete_view_msg;
                if (confirm(confirm_msg)) {
                    _this.options.current_view_visibility = "1";
                    $.ajax({
                        url: "/wf/asset_filter/delete_filter",
                        type: "POST",
                        data: {
                            "id": (_this.custom_get_cookie("asset_data", "filter_name")) || _this.options.filter_name
                        },
                        success: function(msg) {
                            _this.post_modify();
                            _this.reset_custom_cookies();
                        }
                    });
                }
            });
            $(document).on("click.save_filter", _this.options.save_filter_form, function() {
                _this.construct_filter_params();
                var filter_name = $("#filter_name").val(),
                    _visibility = $("#visibility_1").prop('checked') ? "1" : "3",
                    data_hash = _this.options.filter_data_array;
                _this.options.current_view_visibility = _visibility;
                if ($("#filter_save_dialog-content form").valid()) {
                    $(_this.options.save_filter_form).addClass('disabled');
                    _this.save_update_filter(filter_name, data_hash, _visibility, _this.options.is_edit, $(_this.options.edit_filter_option).data('is_pop_up'));
                    _this.options.current_tree_value = null;
                    _this.options.is_unsaved = false;
                    _this.custom_set_cookie("asset_data", "unsaved_view", "false");
                    _this.custom_set_cookie("asset_data", "is_custom_column", "false");
                    _this.custom_set_cookie("asset_data", "ci_type_changed", "false");
                }
            });


            $(document).on("change.bulk_edit_checkbox", _this.options.bulk_edit_checkbox, function(e) {
                _checkbox = $(this);
                if (_checkbox.parents(".span6").find("input.field").hasClass("new_product"))
                    $(_this.options.bulk_edit_vendor_field).siblings("input.update-check-for-fields").prop("checked", _checkbox.prop("checked"));
                if (_checkbox.parents(".span6").find("select.field").hasClass("vendor")) {
                    $(_this.options.bulk_edit_product_field).siblings("input.update-check-for-fields").prop("checked", _checkbox.prop("checked"));
                    if (!$(_this.options.bulk_edit_vendor_field).val()) {
                        $(".bulk_update_info").remove();
                        $(_this.options.label_display_info).insertAfter(_this.options.bulk_edit_vendor_field);
                        $(".bulk_update_info").text(_this.options.data_lang.bulk_update_product_select_messsage);
                    }
                }
                if (!_checkbox.prop("checked")) {
                    _checkbox.parents(".span6").find("select.field:has(option[value='']),input.field").val('').trigger('change');
                }
                if (_checkbox.parents(".span6").find(".warranty_validity").length || _checkbox.parents(".span6").find(".install_acquisition").length || _checkbox.parents(".span6").find(".expiry_license").length)
                    $(".field.warranty_validity,.field.validity_field,.field.expiry_license,.field.install_acquisition").parents(".span6").find("input.update-check-for-fields").prop("checked", _checkbox.prop("checked"));
            });

            $(document).on("click.bulk_update_btn", _this.options.bulk_update_btn, function(e) {
                $($(this).data('target')).off(".modal.submit");
                var items_count = _this.checkedItems().length;

                $($(this).data('target')).find(".modal-header").prepend("<div class='pull-right total-records'>"+ _this.options.data_lang.total_number_records +" : <strong>" + items_count + "</strong>");
                $($(this).data('target')).find(".modal-footer").prepend("<div class='pull-left'><div id='bulk-update-load' class='hide'><div class='sloading loading-small'></div></div></div>");
            });

            $(document).on("click.modal.submit", "body.cmdb-list [data-submit='modal']:not([disabled])", function(e) {
                e.preventDefault();
                e.stopPropagation();
                _this.check_selected_options();
            });

            $(document).on("change.bulk_edit_ci_type", _this.options.bulk_edit_ci_type, function() {
                var _data = {},
                    _ci = $(this).val();
                if (_ci != _this.options.ci_type_id && _ci) {
                    _data.ci_type_changed = { 'old': _this.options.ci_type_id, 'new': _ci };
                    alert(_this.options.data_lang.bulk_update_type_change_warning);
                }
                if (_this.options.ci_type_id && !_ci)
                    _ci = _this.options.ci_type_id;
                if (!_ci)
                    $("#accordion").empty();
                else {
                    $("#bulk-submit").addClass("disabled");
                    $("#add_new_product").html("<div class='sloading loading-small'></div>");
                    $("#accordion").html("<div class='sloading loading-small loading-block'></div>");
                    _data.ci_type_id = _ci;
                    $.ajax({
                        url: "/cmdb/items/fetch_fields_for_update",
                        data: _data,
                        type: "get",
                        complete: function() {
                            $("#bulk-submit").removeClass("disabled");
                        }
                    });
                }
            });

            $(document).on("change.custom_bulk_options", _this.options.bulk_edit_fields, function() {
                _fields = $(this);
                if (_fields.val()) {
                    _fields.parents(".span6").find("input.update-check-for-fields").prop("checked", true);
                    if (_fields.parents(".span6").find(".warranty_validity").length || _fields.parents(".span6").find(".install_acquisition").length || _fields.parents(".span6").find(".expiry_license").length) {
                        $(".field.warranty_validity,.field.validity_field,.field.expiry_license,.field.install_acquisition").parents(".span6").find("input.update-check-for-fields").prop("checked", true);
                        if (($("select.field.warranty_validity").val() || $("select.field.warranty_validity").parents(".span6").find("select.months").val()) && $(".field.install_acquisition").val() && $(".field.install_acquisition").next().val()) {
                            var acq_date = $(".field.install_acquisition").datepicker('getDate');
                            var mths_to_add = 0;
                            mths_to_add += +$("select.warranty_validity.year").val() * 12;
                            mths_to_add += +$("select.months").val();
                            $(".field.expiry_license").datepicker('setDate', acq_date.addMonths(mths_to_add));
                            $(".field.expiry_license").next().val(current_user_time_format['set_midnight']);
                            jQuery(".field.expiry_license").prev().addClass("active");
                        }
                    }
                }
            });

            $(document).on("change.bulk_product_change", _this.options.bulk_edit_product_field, function() {
                $(_this.options.bulk_edit_vendor_field).html("<div class='sloading loading-small'></div>");
                var id = $(_this.options.bulk_edit_product_field).select2('val');
                if (id)
                    $.ajax({
                        url: "/itil/products/fetch_vendor_details",
                        data: { product_id: id },
                        type: "post",
                        success: function(result) {
                            if (!_this.options.newVendorComponentEnabled) {
                                var option = "<option></option>";
                                $(".bulk_update_info").remove();
                                for (var i = 0; i < result.result.length; i++) {
                                    option += "<option value=" + result.result[i].vendor.id + "> " + result.result[i].vendor.name + "</option>";
                                }
                                $(_this.options.bulk_edit_vendor_field).html(option).select2();
                            } else{
                               $(_this.options.bulk_edit_vendor_field).select2('val', null); 
                            }
                            $("select#warranty_years,select#warranty_months,select#validity_years,select#validity_months").val('').trigger("change");
                            $(".field.install_acquisition,.field.expiry_license").parents(".date_time_box").find("input").val('').trigger("change");
                            if (!$(_this.options.bulk_edit_product_field).hasClass("bulk_required")) {
                                $("select#warranty_years,select#warranty_months,select#validity_years,select#validity_months").parents(".span6").find(".update-check-for-fields").prop("checked", false);
                                $(".field.install_acquisition,.field.expiry_license").parents(".span6").find(".update-check-for-fields").prop("checked", false);
                            }
                            $(_this.options.bulk_edit_vendor_field).siblings("input").prop("checked", true);
                        }
                    });
            });

            $(document).on("change.bulk_vendor_change", _this.options.bulk_edit_vendor_field, function() {
                var _vendor_id = $(_this.options.bulk_edit_vendor_field).val(),
                    _product_id = $(_this.options.bulk_edit_product_field).val(),
                    warranty_years,
                    warranty_months,
                    quantity;
                if (_vendor_id)
                    $.ajax({
                        url: "/itil/products/fetch_product_vendor_info",
                        data: { product_id: _product_id, vendor_id: _vendor_id },
                        type: "post",
                        success: function(result) {
                            quantity = result.product_vendor.quantity;
                            warranty_years = Math.floor(result.product_vendor.warranty / 12);
                            warranty_months = result.product_vendor.warranty % 12;
                            $("#warranty_years").select2('val', warranty_years);
                            $("#validity_years").select2('val', warranty_years);

                            $("#warranty_months").select2('val', warranty_months);
                            $("#validity_months").select2('val', warranty_months);
                            $(".bulk_update_info").remove();
                            $(_this.options.label_display_info).insertAfter(_this.options.bulk_edit_vendor_field);
                            if ($("#warranty_years").length)
                                $(".bulk_update_info").text(_this.options.data_lang.bulk_update_hardware_warranty);
                            else
                                $(".bulk_update_info").text(_this.options.data_lang.bulk_update_software_warranty);
                            $(".field.warranty_validity,.field.validity_field,.field.expiry_license,.field.install_acquisition").parents(".span6").find("input.update-check-for-fields").prop("checked", true);
                        }
                    });
            });

            $(document).on("change.bulk_edit_deparment", _this.options.bulk_edit_department_field, function() {
                $("#cmdb_config_item_user_id").val('').trigger('change');
            });

            $(document).on("change.bulk_edit_date_form", _this.options.bulk_edit_date_time, function() {
                if ($(this).val() && !$(this).next().val())
                    $(this).next().val(_this.options.DEFAULT_TIME_VAL).trigger("change");
            });

            $(document).on("click.custom_label_event", _this.options.bulk_edit_checkbox + "+label", function() {
                $(this).prev("input").prop("checked", !$(this).prev("input").prop("checked")).trigger("change");
            });

            $(document).on('click.dept_collaborator', "#department-container a.department_id", function() {
                $("#department-container a.department_id").removeClass('active');
                $(this).addClass('active');
                _this.options.oTable.fnDraw();
                $('#department-container .drop-right.nav-trigger #active_option').text($(this).text());
            });

            $(document).on('click.export_cis', '#export_cis', function(){
                _this.options.parse_all_fields = true;
                _this.construct_filter_params();
                jQuery('#export_cis').attr('data-selected-filters', ItilUtil.jsonStringifyWrapper(_this.options.filter_data_array));
                _this.options.parse_all_fields = false;
            });

            $(document).on("click.custom_reorder", "#apply_reorder", function() {
                if (_this.options.is_unsaved) {
                    _this.custom_set_cookie("asset_data", "is_custom_column", "true");
                    _this.custom_set_cookie("asset_data", "ci_type_changed", "false");
                }
                var _items = {},
                    _filter_name = _this.custom_get_cookie("asset_data", "filter_name") || _this.options.filter_name,
                    _data = {
                        id: _filter_name,
                        unsaved: !!(_this.options.is_unsaved),
                        is_custom_column: String(_this.custom_get_cookie("asset_data", "is_custom_column") == "true"),
                        ci_type_changed: String(_this.custom_get_cookie("asset_data", "ci_type_changed") == "true")
                    },
                    selected_items = [];
                $('#column_customization_options').hide();
                $(_this.options.column_customizer_cont).removeClass('open');
                $('#column_customization_options input:checked').each(function(_i, _e) {
                    _items[$(_e).val()] = _i + 1;
                    selected_items.push($(_e).next("span").text().trim());
                });
                _data.selected_columns = _items;

                $("#rightCol #table_load_cont").removeClass("hide");
                $.ajax({
                    type: "POST",
                    url: "/cmdb/asset_personalised_columns_view/save",
                    dataType: 'json',
                    data: _data,
                    success: function(data) {
                        if(data.hasOwnProperty('reset') && data.reset) {
                            window.location.href = '/cmdb/items';
                        } else {
                            $('#search_column input').val('');
                            _this.render_column_reorder(_filter_name, (_this.options.filter_name == "all_assets"));
                        }
                    }
                });

            });
            $(document).on('click', "#column_customization_options", function(event) {
                event.stopPropagation();
            });
            $(document).on("click.custom_sort", '#cmdb_data_table_wrapper th:not(".sorting_disabled")', function() {
                if (_this.options.sort_time_out) clearTimeout(_this.options.sort_time_out);
                var _that = $(this);
                _this.options.sort_time_out = setTimeout(function() {
                    filter_name = _this.custom_get_cookie("asset_data", "filter_name")
                    if (filter_name && filter_name != "trash" && !_this.options.is_unsaved) {
                        var _data = {
                            id: filter_name
                        };
                        _data.column_name = _that.data("col-name");
                        _data.order = _that.attr("class").split("_")[1];
                        $.ajax({
                            type: "POST",
                            url: "/cmdb/asset_personalised_columns_view/save_sort",
                            dataType: 'json',
                            data: _data
                        });
                    }
                }, _this.options.SORT_TIME_OUT_DURATION);
            });

            $('#search_column input').on("input.column_search", function() {
                var term = $(this).val(),
                    line_items = $(this).parents('.dropdown-menu').find(".line-item"),
                    clearButton = $('#clear_column_search');
                $(this).parents('.dropdown-menu').find('#no_row').remove();
                
                // Show/hide clear button based on input value
                if (term.length > 0) {
                    clearButton.show();
                } else {
                    clearButton.hide();
                }
                
                line_items.each(function(index, item) {
                    var item_text = $(item).find('label').text();
                    if (item_text.toUpperCase().indexOf(term.toUpperCase()) >= 0)
                        $(item).show();
                    else
                        $(item).hide();
                });
                if (line_items.find(":visible").length == 0 && term != "") {
                    var first_ele = $(this).parents('.dropdown-menu').find(".line-item:first"),
                        div = $('<div>').addClass("pl15").attr("id", "no_row").text(_this.options.data_lang.no_match_found_msg);
                    first_ele.before(div);
                }
            });

            // Clear button click handler
            $('#clear_column_search').on("click", function() {
                var input = $('#search_column input'),
                    line_items = input.parents('.dropdown-menu').find(".line-item");
                
                // Clear the input value
                input.val('');
                
                // Hide the clear button
                $(this).hide();
                
                // Show all line items
                line_items.show();
                
                // Remove "no match found" message if present
                input.parents('.dropdown-menu').find('#no_row').remove();
            });

            $("#page-slider .slider_btn,.page-filter .slider_btn").on("click.custom_resize", function() {
                setTimeout(function() {
                    $(window).trigger("resize")
                }, 1000)
            });

            $(document).on("click.column_select", "#column_customization_options input[type='checkbox']", function() {
                _this.check_column_limit();
            });

            // On redirection, remove cookie set in asset detail page for cloud list page redirection
            if(+getCookie('cmdb_redirect_to_cloud')){
                var linkSelector = 'a[href="/cmdb/items/' + getCookie('cmdb_redirect_to_cloud') + '"]';
                $(document).off('click', linkSelector).on('click', linkSelector, function() { deleteCookie('cmdb_redirect_to_cloud') });
            }
        },
        unbind_events: function() {
            if ($("body>#filter_save_dialog").length)
                $("body>#filter_save_dialog").remove();
            $('#search_column input').off(".column_search");
            $('#clear_column_search').off("click");
            $("#page-slider .slider_btn,.page-filter .slider_btn").off(".custom_resize");
            $(document).off(".delete_filter .edit_filter .save_filter .ci_type .reset_asset_filter .numeric .filter_fields .custom_change .custom_more .clear_trash_btn .data_table_search .enter_save_as_submit .clear_trash_btn .destroy_btn .restore_btn .delete_btn .bulk_update_btn .asset_list_view .bulk_edit_checkbox .bulk_edit_submit .bulk_update_btn .bulk_print_asset_tag .bulk_edit_ci_type .bulk_product_change .bulk_vendor_change .bulk_edit_date_form .custom_label_event .dept_collaborator .custom_reorder .custom_sort .column_btn .column_select .export_cis")
        },
        setSaveFilterWsInfo: function() {
            var workspaceInfoEl = $('.filter-workspace-info');
            if (workspaceInfoEl.length) {
                var workspace = jQuery("#workspace_id option:selected");
                if (workspace && workspace.val() > 1) {
                    workspaceInfoEl.removeClass('hide');
                    workspaceInfoEl.find('.workspace-name').text(workspace.text());
                } else {
                    workspaceInfoEl.addClass('hide');
                }
            }
        }
    }
})(window.jQuery);
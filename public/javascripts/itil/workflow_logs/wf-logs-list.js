var wf_logs_page_meta = {};
function getQueryData() {
    var data = jQuery(".log-filter").serializeObject();
    data["sort"] = wf_logs_page_meta.sortInfo;
    data["cursor"] = wf_logs_page_meta.cursor;
    data['pageless'] = true;
    params = get_time_range(data);
    return params;
}
window.WorkflowTableView = function(options) {
    wf_logs_page_meta.sortableData = options.sortableData;
    function fetchDetails(payload, fetchHeaders) {
        this.tableView.loader(true);
        jQuery("#table_view_nodata").addClass("hide");
        payload = payload || {};
        var ajaxOpts = {};
        ajaxOpts.url = WF_LOG_CONSTANTS.API_URL_LIST.FILTERED_INDEX;
        payload.list_headers = fetchHeaders;
        var date_val = new Date(moment().subtract(1, 'months'));
        payload.start_time = payload.start_time || date_val.toDateString();
        payload.end_time = payload.end_time || new Date().toDateString();
        if (!fetchHeaders && this.updated_at) {
            payload.updated_at = this.updated_at;
        }
        ajaxOpts.data = ItilUtil.protoJSONStringify(payload);
        ajaxOpts.contentType = "application/json";
        ajaxOpts.dataType = "json";
        ajaxOpts.type = "POST";
        ajaxOpts.success = jQuery.proxy(function(response) {
            if (response.data) {
                wf_logs_page_meta.cursor = response.cursor;
                wf_logs_page_meta.sortInfo = response.sort_info;
                wf_logs_page_meta.curr_count = response.curr_count
                this.tableView.setData(response.data);
                this.tableView.dataCount = response.count
            }
            if (response.headers) {
                this.tableView.setColumns(response.headers);
                fetchHeaders = true;
            }
            if (response.updated_at) {
                this.updated_at = response.updated_at;
            }
        }, this);
        ajaxOpts.error = jQuery.proxy(function(e) {
            if (e.status == 401 || e.status == 403) {
                window.location.href = "/support/login";
            } else {
                if (!this.tableView.data.length) {
                    this.tableView.setData([]);
                }
                toastr.error(I18n.t("js_translations.ticket_table_ui.table_error_msg"));
            }
        }, this);
        ajaxOpts.complete = jQuery.proxy(function(xhr) {
            var responseData = {};
            try {
                responseData = JSON.parse(xhr.responseText);
            } catch (e) {}
            if ((!this.tableView.data.length && !responseData.data) || (responseData.data && !responseData.data.length)) {
                var template = HBSUtils.getTemplate('workflows/no_info')({});
                var no_data_container = jQuery("#table_view_nodata").length ? jQuery("#table_view_nodata") : jQuery("#workflow-list");
                no_data_container.html(template).removeClass("hide");
                jQuery("#table_view_loader, #table-list-view").addClass("hide");
                jQuery("#initial_loader").remove();
                return false;
            }
            if (fetchHeaders) {
                this.tableView.renderTableView();
            } else {
                this.tableView.loader(false);
                this.tableView.updateDataTable();
            }
        }, this);
        privateApiAjax(ajaxOpts)
    }

    //Customized Formats to define how the data has to be rendered in specific column
    function getColumnFormats() {
        var columnFormats = {
            'status': function(aaData, name) {
                var state = "<span class='" + name + " status_style";
                state += "'><span class= '' ></span>";
                state += I18n.t("js_translations.workflow_apps." + name);
                state += "</span>";
                return state;
            },
            'source_type': function(data, name) {
                return "<span>" + I18n.t("js_translations.workflow_apps." + name) + "</span>";
            },
            'node_type': function (data, name) {
               return "<span>" + I18n.t("js_translations.execution_logs.nodes." + name) + "</span>";
            },
            'node_details': function(data, name) {
               return getColumnNodeData(name, 'node_details', data.aData.node_context_data, data.aData.id, data.aData.node_type);
            },
            'message': function(data, name) {
               return getColumnNodeData(name, 'message', data.aData.node_context_data, (data.aData.id || '').replace('<span>','').replace('</span>',''), data.aData.node_type);
            },
            'node_context_data': function(data, name) {
                var col_detail = ';'
                if(data.aData.node_type.includes('webrequest')){
                   col_detail ='<span class="message tooltip" data-ellipsis="true" title="'+name+'">' + name + '</span>';
                 }
                 return col_detail;
             },
             'node_label': function(data, name) {
                var aData = (data && data.aData) ? data.aData : {},
                    subflow = aData.subflow,
                    loopBlock = aData.loop_block,
                    subflowTitle = aData.subflow_title || '',
                    loopBlockTitle = aData.loop_block_title || '';

                function buildInfoHtml(type, title, cssClass, displayText) {
                    var safeTitle = ItilUtil.escapeSpecialChars(title || displayText);
                    var html = '';
                    html += '<div class="mt7 mb7">';
                    html += '<div class="' + cssClass + '" data-original-title="' + type + ': ' + safeTitle + '" twipsy-content-set="true">';
                    html += '<i class="ficon-info_icon"></i>';
                    html += '<span> ' + displayText + ': ' + safeTitle + ' </span>';
                    html += '</div></div>';
                    return html;
                }

                if (subflow && loopBlock) {
                    var html = '<span>' + name + '</span>';
                    html += buildInfoHtml('Loop', loopBlockTitle, 'loop-details', 'Loop');
                    html += buildInfoHtml('Subflow', subflowTitle, 'subflow-details', 'Subflow');
                    return html;
                }

                if (subflow) {
                    return '<span>' + name + '</span>' +
                    buildInfoHtml('Subflow', subflowTitle, 'subflow-details', 'Subflow');
                }

                if (loopBlock) {
                    return '<span>' + name + '</span>' +
                    buildInfoHtml('Loop', loopBlockTitle, 'loop-details', 'Loop');
                }

                return '<span>' + name + '</span>';
            }
        };
        return columnFormats;
    }

    function getColumnNodeData(node_title, name, nodeContextData, nodeDataId, nodeType){
        var isWebRequestNode = (nodeType == 'webrequest' || nodeType == ("<span>" + I18n.t("js_translations.execution_logs.nodes.webrequest") + "</span>"));
        if (name == 'message' && isWebRequestNode) {
            return '<div class="'+name+'" data-ellipsis="true" title="'+name+'">' + node_title + '</div>' + '<div class="web_view" web_view_more='+ String(nodeDataId) 
            +'><a class="webreq_view_more" href="javascript:void(0)" data-classes="side-modal" rel="freshdialog" data-column ="'+name+'" data-target="#webrequest_log" data-template-footer="">' 
            + I18n.t('js_translations.readmore.view_more') + '</a></div><textarea class="webrequest_details hide">'+ ItilUtil.protoJSONStringify(nodeContextData) +'</textarea>';
        }else {
            return '<span class='+name+' data-ellipsis="true" title="'+node_title+'">' + node_title + '</span>'
        }
    }

    function init(addFilters, payload) {
        this.cachedPayload = null;
        if (payload && wfTableView.getInitedState()) {
            this.cachedPayload = payload;
            this.fetchDetails(payload, true);
            return false;
        }
        var emptyTableText = "<span class='empty_text'>" + I18n.t("js_translations.ticket_table_ui.no_ticket_view") + "<br/>";
        var table_view_configs = {
            containerSelector: "#workflow-list",
            module: 'workflow',
            columnsCustomizable: true,
            customizeBtnLabel: false,
            checkBoxEnabled: false,
            checkboxAttribute: '',
            defaultColWidth: "120px",
            emptyTableText: emptyTableText,
            sortableTable: true,
            sortableData: wf_logs_page_meta.sortableData,
            colStorageObjName: "workflow_table_" + window.account_attributes.account_id + "_" + window.current_user_id,
            customColWidths: {
                "ts": "200px",
                "source": "200px",
                "source_type": "120px",
                "workflow_title": "250px",
                "status": "170px",
                "node_label": "250px",
                "id": "300px",
                "message": "200px",
                "node_details": "150px",
                "node_type": "150px"
            },
            drawCallback: jQuery.proxy(function() {
                jQuery('#pageless-loader').remove();
                init_pageLoad();
                jQuery(".message > span, .subflow-details, .loop-details").twipsy({
                    maxOffsetWidth: 200,
                    template: '<div class="twipsy-arrow"></div><div class="twipsy-inner big system-messge"></div>'
                });
            }, this),
            rowCallback: function(row, data) {
                var timestamp = data.ts.replace(/<\/?span[^>]*>/g,""),
                    format = jQuery("html").data("dateFormat"),
                    display_val = timestamp ? "<span>"+ ItilUtil.getDateTime(timestamp, 'filter_format', true) +"</span>" : '-',
                    poistion = this.COLUMNS.findIndex(function(col) { return col.name == "ts" });
                jQuery("td:eq("+poistion+")", row).html(display_val);
            },
            columnDataFormat: getColumnFormats(),
            colUpdateAPI: WF_LOG_CONSTANTS.API_URL_LIST.COLUMN_SAVE,

            colUpdateCallback: jQuery.proxy(function(columns) {
                var payload = this.cachedPayload;
                delete payload.filter_name;
                payload.init_pageload = false;
                jQuery("#ticket-toolbar-bottom").empty();
                this.fetchDetails(payload, true);
                var pos = columns.ts !== undefined ? columns.ts - 1 : Object.keys(columns || {}).length;
                this.tableView.sortableData = [[pos, wf_logs_page_meta.sortInfo.order]];
            }, this)
        };
        this.tableView = new TableView(table_view_configs);
        var initialPayload = {};
        if (addFilters) {
            initialPayload = jQuery(".log-filter").serializeObject();
            initialPayload.init_pageload = true;
            wf_logs_page_meta.pageLoadButton = true
            delete initialPayload.filter_name;
        }
        this.cachedPayload = initialPayload;
        this.fetchDetails(initialPayload, true);

        jQuery("#sliding,#page-slider").click(function() {
            setTimeout(function() {
                jQuery('#table-list-view').resize()
            }, 200);
        });
        this.inited = true;
    }

    function destroy() {
        if (this.tableView) this.tableView.unbindEvents();
        this.tableView = null;
        this.inited = false;
        jQuery("#ticket-toolbar-bottom").empty();
    }

    function getInitedState() {
        return this.inited;
    }

    function init_pageLoad(){
        if(wf_logs_page_meta.curr_count < 30){
            jQuery(".exec-list-page #ticket-list-body #load_button-container").remove();
            return
        }
        var ele = jQuery(".exec-list-page #ticket-list-body #load_button-container");
        if (ele.length==0){
            var table_list = jQuery(".exec-list-page #tickets-expanded");
            loadButtonContainer = '<div id="load_button-container" class="load_button-container">'+
                                    '<button class="load_button" type="button" id="load-button">'+ I18n.t("js_translations.workflow_apps.load_more_btn") +'</button>'+
                                '</div>';
            table_list.append(loadButtonContainer)
        }else{
            ele.removeClass("load_button-container-hide")
        }

    }

    return {
        init: init,
        fetchDetails: fetchDetails,
        destroy: destroy,
        getInitedState: getInitedState
    }
};

function get_time_range(data) {
    var current_date = new Date().toDateString();
    if (data.date_select === 'set_date') {
        data['start_time'] = data.exec_date_range.split("-")[0];
        data['end_time'] = data.exec_date_range.split("-")[1];
    } else if (data.date_select === 'yesterday') {
        var date_val = new Date();
        date_val.setDate(date_val.getDate() - 1);
        data['start_time'] = date_val.toDateString();
        data['end_time'] = date_val.toDateString();
    } else if (data.pageless){
        var date_val = new Date();
        date_val.setDate(date_val.getDate() - 30);
        data['start_time'] = date_val.toDateString();
        data['end_time'] = current_date;
    } else if (data.date_select === 'week') {
        var curr = new Date(),
            first = curr.getDate() - curr.getDay(),
            last = first + 6;
        data['start_time'] = new Date(curr.setDate(first)).toDateString();
        data['end_time'] = current_date;
    } else if (data.date_select === 'day'){
        data['start_time'] = current_date;
        data['end_time'] = current_date;
    }
    return data;
};

function set_date_value() {
    if (jQuery('#exec_date_range').val() == '') {
        var ACCOUNT_FORMAT = getDateFormat("filter_format");
        var value = moment().locale('en').subtract(30, 'days').format(ACCOUNT_FORMAT) + " - " + moment().locale('en').format(ACCOUNT_FORMAT);
        
        jQuery("#exec_date_range").val(value);
    }
};
jQuery(document).ready(function($) {
    var ACCOUNT_FORMAT = getDateFormat("filter_format");
    $('#wf_exec_date_range').hide();
  
  function prettifyText(data) {
    if(data){
      $.each(data, function(key, value){
        if(WF_LOG_CONSTANTS.WEBREQUEST_JSON_PARAMS.include(key) && (WF_UTILS.isValidJSON(value, true) || (key == WF_LOG_CONSTANTS.REQUEST_BODY_NEW && typeof(value) === 'string')) ){
            value = WF_UTILS.isValidJSON(value, true) ? JSON.parse(value) : value;
            var old_key = key;
            key = key.replace('_new', '');
            delete data[old_key];
        }
        if (typeof(value) === 'object') {
          data[key] = JSON.stringify(value, null, 2);
        }else if(old_key == WF_LOG_CONSTANTS.REQUEST_BODY_NEW && typeof(value) === 'string'){
          data[key] = value;
        }
      });
      return data;
   }
  };

   $(document).on("click", '.webreq_view_more', function(e) {
        var row_val = jQuery(this).closest('tr'), item = {};
        var rowIndex = row_val.attr('data-row');
        var rowData = wfTableView.tableView.data[rowIndex];
        WF_LOG_CONSTANTS.WEBREQUEST_LOG_PARAMS.each(function(row_data){
            item[row_data] = rowData[row_data];
        });
        // Reading node_details and system message details for webrequest node.
        var webrequestDetailsValue = rowData["node_context_data"] ? ItilUtil.protoJSONStringify(rowData["node_context_data"]) : '';
        var nodeDetails;
        var systemMessage;
        var errorInJSON;
        var contextData;
        if(WF_UTILS.isValidJSON(webrequestDetailsValue, true)){
            contextData = JSON.parse(webrequestDetailsValue);
            nodeDetails = prettifyText(contextData.web_node_details);
            systemMessage = prettifyText(contextData.web_system_message);
            errorInJSON = false;
        } else {
            contextData = webrequestDetailsValue;
            nodeDetails = {};
            systemMessage = {};
            errorInJSON = true;
        }
        var template_data = HBSUtils.getTemplate('workflows/webrequest_log')({log_data: {data: item, node_details: nodeDetails, system_message: systemMessage}, errorInJSON: errorInJSON, context_data: contextData });
        modal_body = jQuery("#webrequest_log").find(".modal-body");
        modal_body.find(".sloading").hide();
        modal_body.html(template_data);
    });

    $(".filter-btn").on("click", function(e) {
        e.preventDefault();
        var data = $(".log-filter").serializeObject();
        if (data.date_select !== '' ){
            data = get_time_range(data);
        }
        data["init_pageload"] = wf_logs_page_meta.pageLoadButton;
        wf_logs_page_meta.pageLoadButton && jQuery(".exec-list-page #ticket-list-body #load_button-container").addClass("load_button-container-hide");
        wfTableView.init(true, data);
    });

    $(".search_box").on('keypress', function(e) {
        var searchTerm = $(this).val();
        if (e.keyCode == 13) {
            wfTableView.init(true, {
                list_headers: true,
                search_term: searchTerm
            });
            wf_logs_page_meta.pageLoadButton && jQuery(".exec-list-page #ticket-list-body #load_button-container").addClass("load_button-container-hide");
        }
    });

    // Clear icon functionality
    function toggleLogsClearIcon() {
        var searchBox = $(".search_box");
        var clearIcon = $("#logs_search_clear");
        var hasValue = searchBox.val().trim().length > 0;
        if (hasValue) {
            clearIcon.removeClass('hide');
        } else {
            clearIcon.addClass('hide');
        }
    }

    // Show/hide clear icon on input
    $(".search_box").on('input keyup', function() {
        toggleLogsClearIcon();
    });

    // Clear icon click handler
    $("#logs_search_clear").on('click', function() {
        $(".search_box").val('');
        toggleLogsClearIcon();
        wfTableView.init(true, {
            list_headers: true,
            search_term: ""
        });
        wf_logs_page_meta.pageLoadButton && jQuery(".exec-list-page #ticket-list-body #load_button-container").addClass("load_button-container-hide");
    });

    // Initial state
    toggleLogsClearIcon();

    $('#refresh-logs-btn').on('click', function(){
        $(".filter-btn").trigger('click');
    });

    $('#date_select').off('change').on('change', function() {
        var input_val = $(this).val();
        if (input_val === 'set_date') {
            var date_val = new Date();
            date_val.setDate(date_val.getDate() - 30);
            var start_date = date_val.clearTime(),
                end_date = new Date();
            $('#exec_date_range').bootstrapDaterangepicker({
                ranges: {},
                startDate: start_date,
                endDate: end_date,
                minDate: start_date,
                maxDate: end_date,
                format: ACCOUNT_FORMAT
            });
            $(".range_inputs, .ranges").hide();
            set_date_value();
            $('#wf_exec_date_range').show();
            $('#exec_date_range').focus();
        } else {
            $('#exec_date_range').val('');
            $('#wf_exec_date_range, .daterangepicker').hide();
        }
    });

    $("#exec_date_range").on('keypress keyup keydown', function(ev) {
        ev.preventDefault();
        return false;
    });

    $("#exec_date_range").on("show", function() {
        $(".ranges .active").click();
    });

    $(document).on("click.custom_sort", '#workflow-list th:not(".sorting_disabled")', function() {
        var colInfo = $(this).attr("class").split(" ");
        var _data = {
            column_name: colInfo[1],
            order: colInfo[2].split("_").last()
        };
        var params_data = $(".log-filter").serializeObject();
        if (params_data.date_select !== '' ){
            params_data = get_time_range(params_data);
        }
        params_data["init_pageload"] = wf_logs_page_meta.pageLoadButton;
        params_data["list_headers"] = true;
        privateApiAjax({
            type: "POST",
            url: WF_LOG_CONSTANTS.API_URL_LIST.SAVE_SORT,
            dataType: 'json',
            data: ItilUtil.jsonStringifyWrapper({
                sort: _data
            }),
            success: function(data) {
                wfTableView.init(true, params_data)
            },
            error: function(data) {
                ItilUtil.showToastr(I18n.t("js_translations.workflow_apps.sort_error"), "error");
            }
        });
    });

    $(document).on("click", '#load-button', function() {
        var table_list = jQuery(".exec-list-page #tickets-expanded");
        var loaderHtml = '<div id="pageless-loader">'+
                            '<div class="text-center" colspan="4">'+
                                '<div class="loading-box"></div>'+
                            '</div>'+
                        '</div>';
        table_list.append(loaderHtml)
        jQuery(".exec-list-page #ticket-list-body #load_button-container").addClass("load_button-container-hide")
        privateApiAjax({
            type: "POST",
            url: WF_LOG_CONSTANTS.API_URL_LIST.FILTERED_INDEX,
            dataType: 'json',
            data: ItilUtil.jsonStringifyWrapper(getQueryData()),
            contentType: "application/json",
            success: function(res, err) {
                jQuery('#pageless-loader').remove();
                wf_logs_page_meta.curr_count = res.curr_count;
                wf_logs_page_meta.count = res.count;
                if (res && res.curr_count == 0) {
                    jQuery(".exec-list-page #ticket-list-body #load_button-container").remove();
                    return false;
                }
                wf_logs_page_meta.cursor = res.cursor;
                wf_logs_page_meta.sortInfo = res.sort_info;
                if (res.data !== undefined){
                    jQuery.merge(wfTableView.tableView.data, res.data);
                    wfTableView.tableView.updateDataTable();
                }
            },
            error: function(data) {
                ItilUtil.showToastr(I18n.t("js_translations.workflow_apps.sort_error"), "error");
            }
        });
    });
    $(document).on("click", '.log-filter .reset-wf-filter', function() {
        jQuery('.log-filter select').val('0').trigger('change');
    });
});

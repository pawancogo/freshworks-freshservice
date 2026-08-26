jQuery(document).ready(function ($) {
    var osrTemplates = HBSUtils.getTemplates('workflow_osr/');
    var osrTemplatesIndex = osrTemplates["index"];
    var osrTemplatesForm = osrTemplates["form"];

    var osrTable;

    function workflowOsrIndex() {
        var pageNum = 0;
        osrTable = jQuery('#wf-server-table').dataTable({
            "bFilter": false,
            "bLengthChange": false,
            "iDisplayLength": 15,
            "sPaginationType": "ellipses", // using custom plugin
            "bServerSide": true,
            "bProcessing": true,
            "sDom": '<"mt20 mr10"<"table_top_paging pull-right mb10">i>tpr',
            "oLanguage": {
                "sProcessing": I18n.t('js_translations.loading'),
                "sInfo": "_START_ - _END_ " + I18n.t('js_translations.common.of') + " _TOTAL_"
            },
            "sAjaxSource": OSR_CONSTANTS.API_URL_LIST.INDEX,
            "sAjaxDataProp": "data",
            "fnServerData": function(sSource, data, fnCallback, oSettings) {
                jQuery('#osr-loader').show();
                jQuery('#wf-server-list').hide();
                pageNum = (data[3].value / 15) + 1;
                oSettings.jqXHR = privateApiAjax({
                    url: sSource,
                    "data": {
                        "page_number": pageNum
                    },
                    "success": function(res) {
                        if (res.data && res.data.length == 0) { // no records state
                            jQuery('#osr-loader').hide();
                            jQuery('#wf-server-list').hide();
                            jQuery('#no-server-img').show();
                        } else if (res.data && res.data.length > 0) {
                            jQuery('#osr-loader').hide();
                            jQuery('#wf-server-list').show();
                            jQuery('#no-server-img').hide();
                        }

                        if (res.total_count > 15)
                            jQuery('.dataTables_paginate, .table_top_paging').show();
                        else
                            jQuery('.dataTables_paginate, .table_top_paging').hide();

                        res.iTotalRecords = res.total_count;
                        res.iTotalDisplayRecords = res.total_count;
                        fnCallback(res);
                    },
                    error: function(err) {
                        jQuery('#osr-loader').hide();
                        jQuery('#wf-server-list').hide();
                        jQuery('#no-server-img').show();
                    }
                });
            },
            "aaSorting": [],
            "aoColumns": [{
                "bSortable": false,
                "sDefaultContent": '',
                "fnRender": function(row_data) {
                    return osrTemplatesIndex({
                        item: row_data.aData
                    });
                }
            }]
        });
    }

    $(document).on('click', '.orch-tabs a', function() {
        if ($(this).parent().hasClass('active') && $(this).attr('id') === 'orch-server-tab' && jQuery('#wf-server-table').children().length == 0) {
            workflowOsrIndex();
        }
    });

    $(document).on('click', '.add-server-desc', function() {
        $(this).hide();
        $(".osr-desc").show();
    });

    $(document).on('click', '#create_new_record', function() {
        $('#osr-create').trigger('click');
    });

    $(document).on('click', '.create-server', function() {
        $("#new-server-container-content").html(osrTemplatesForm({
            page: 'new'
        }));
    });

    $(document).on('click', '.secret-icon', function() {
        ItilUtil.copyInputContent('#edit-server-form .osr-key');
        $(this).attr("title", I18n.t('js_translations.orchestration_center.workflow_osr.copied'));
        if (this._tippy) {
            this._tippy.setContent(this.title);
            this._tippy.show();
        }
    });

    $(document).on('click', '#key-regen', function() {
        $('#edit-server-form').hide();
        $('#osr-key-regen').show();
    });

    $(document).on('click', '#osr-secret-cancel, #hide-osr-regen, #osr-delete-cancel', function() {
        $('#osr-key-regen').hide();
        $('#osr-delete').hide();
        $('#edit-server-form').show();
    });

    $(document).on('click', '#delete-server', function() {
        $('#edit-server-form').hide();
        $('#osr-delete').show();
    });

    $(document).on('click', '.osr-row', function() {
        $(this).find('.osr_name').trigger('click');
    });

    $(document).on('click', '.server-save-new', function() {
        if ($('.new-server-form').valid()) {
            var server_name = $("#new-server-form .osr-name").val(),
                server_desc = $("#new-server-form #server-desc-box").val();
            privateApiAjax({
                type: "POST",
                url: OSR_CONSTANTS.API_URL_LIST.CREATE,
                data: ItilUtil.protoJSONStringify({
                    name: server_name,
                    description: server_desc
                }),
                success: function(res) {
                    osrTable.fnDraw();
                    $(".modal .close").click();
                    toastr.success(I18n.t("js_translations.orchestration_center.workflow_osr.create_success"));
                },
                error: function(err) {
                    if (err.responseText !== undefined) {
                        var err_msg = JSON.parse(err.responseText).message || 'something_wrong';
                    }
                    $(".modal .close").click();
                    if (err_msg == 'something_wrong') {
                        toastr.error(I18n.t("js_translations.common.something_went_wrong"));
                    } else {
                        toastr.error(I18n.t("js_translations.orchestration_center.workflow_osr." + err_msg));
                    }
                }
            });
            $("#osr-create").removeAttr('data-classes');
        }
    });

    $(document).on('click', '.server-save-edit', function() {
        if ($('.edit-server-form').valid()) {
            var server_desc = $("#edit-server-form #server-desc-box").val(),
                server_id = $("#edit-server-form").data("id");
            privateApiAjax({
                type: "PUT",
                url: OSR_CONSTANTS.API_URL_LIST.UPDATE.replace('{id}', server_id),
                data: ItilUtil.protoJSONStringify({
                    flintUid: server_id,
                    description: server_desc
                }),
                success: function(res) {
                    var osr_id = $("#edit-server-form").data("id");
                    var osr_row = $('#wf-server-table [data-id=' + osr_id + ']');
                    osr_row.find('.osr_description').text(res.data.description);
                    $(".modal .close").click();
                    toastr.success(I18n.t("js_translations.orchestration_center.workflow_osr.update_success"));
                },
                error: function(err) {
                    if (err.responseText !== undefined) {
                        var err_msg = JSON.parse(err.responseText).message || 'something_wrong';
                    }
                    $(".modal .close").click();
                    if (err_msg === 'something_wrong') {
                        toastr.error(I18n.t("js_translations.common.something_went_wrong"));
                    } else {
                        toastr.error(I18n.t("js_translations.orchestration_center.workflow_osr." + err_msg));
                    }
                }
            });
        }
    });

    $(document).on('click', '.osr_name', function(e) {
        e.stopPropagation();
        $("#server-edit-modal-content").html("<div class='sloading loading-block'></div>");
        var server_id = $(this).data('itemId');
        privateApiAjax({
            url: OSR_CONSTANTS.API_URL_LIST.SHOW.replace('{id}', server_id),
            type: 'GET',
            success: function(res) {
                $("#server-edit-modal-content").html(osrTemplatesForm({
                    osr_item: res.data,
                    page: 'edit'
                }));
                if (res.data.description == "") {
                    $(".add-server-desc").show();
                } else {
                    $(".add-server-desc").hide();
                    $(".osr-desc").show();
                }
            },
            error: function(err) {
                toastr.error(I18n.t("js_translations.common.something_went_wrong"));
            }
        });
    });

    $(document).on('click', '#osr-delete-submit', function() {
        var server_id = $("#edit-server-form").data("id");
        privateApiAjax({
            type: 'DELETE',
            url: OSR_CONSTANTS.API_URL_LIST.DELETE.replace('{id}', server_id),
            success: function(res) {
                osrTable.fnDraw();
                $(".modal .close").click();
                toastr.success(I18n.t("js_translations.orchestration_center.workflow_osr.destroy_success"));
            },
            error: function(err) {
                $(".modal .close").click();
                toastr.error(I18n.t("js_translations.common.something_went_wrong"));
            }
        });
    });

    $(document).on('click', '#osr-secret-submit', function() {
        var server_id = $("#edit-server-form").data("id");
        privateApiAjax({
            type: 'GET',
            url: OSR_CONSTANTS.API_URL_LIST.REGENERATE.replace('{id}', server_id),
            success: function(res) {
                $('#edit-server-form .osr-key').val(res.data.secret_key);
                $('#osr-key-regen').hide();
                $('#edit-server-form').show();
                toastr.success(I18n.t("js_translations.orchestration_center.workflow_osr.regen_success"));
            },
            error: function(err) {
                $(".modal .close").click();
                toastr.error(I18n.t("js_translations.common.something_went_wrong"));
            }
        });
    });
});
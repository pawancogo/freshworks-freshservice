!(function($) {
    window.childTicket = function(options) {
        var globals = {
            copy_data_chkbx: "#copy_parent_ticket_details",
            child_form: "#NewChildTicket",
            attach_cont: "#child_ticket_attachment",
            child_tags: "#helpdesk_tags",
            child_attach: "#child_ticket_attachment .attachments-wrap .attachment_list",
            child_attach_val: "#child_attachments",
            child_ticket_submit: "#child_ticket-submit",
            parent_delete: "#NewChildTicket .attachment_list .list_element a.delete",
            modal_dom: "#child_ticket",
            loading_mask: "<div class='copy_parent_load sloading loading-small loading-block'>",
            child_overlay: "#child_overlay",
            parent_attch_cont: ".attachments-wrap",
            cc_emails: "#cc_emails_sec",
            custom_tags: ".default_tags a.custom_close",
            child_ticket_group: "#child_ticket_group_id",
            child_ticket_agent: "#child_ticket_responder_id",
            child_requester: "#child_ticket_requester_id",
            child_cmdb_ci: "#cmdb_config_item_user_id",
            is_data_cached: false,
            is_submit: false,
            cached_parent_data: {},
            cached_dom_obj: null,
            selected_agent: {},
            selected_dept: {},
            cached_agent_date_time: {},
            cached_child_ci: []
        };
        this.options = $.extend({}, globals, options)
    }
    childTicket.prototype = {
        create: function() {
            if(this.options.detach_events){
                this.detach_events();
            }
            $('.optional_cc_new_requester').hide();
            this.attach_event_handlers();
            this.init_tags();
            this.init_req_email();
            this.init_ci_list();
            this.options.cached_agent_date_time.date_val = $(this.options.child_form).find('input.date').first().val();
            this.options.cached_agent_date_time.time_val = $(this.options.child_form).find('input.time_input').first().val();
            $("#child_ticket").ready(function() {
                setTimeout(function() {
                    $("#child_ticket_ticket_type").select2('disable', true);
                }, 500)
            });
        },
        attach_event_handlers: function() {
            var self = this;
            $(self.options.child_form).die();
            $(self.options.child_ticket_submit).die();
            $(self.options.parent_delete).die();
            $('#child_ticket_status').die();
            $('#TicketProperties #helpdesk_ticket_status').die();
            $('#TicketProperties #helpdesk_ticket_status').live('change', function() {
                self.remove_closure_warning();
            });
            $(self.options.child_ticket_group).on("change", function(e) {
                $(self.options.child_ticket_agent)
                    .html("<option value=''>...</option>");
                $.ajax({
                    type: 'GET',
                    url: '/helpdesk/commons/group_agents/' + $(this).val(),
                    contentType: 'application/text',
                    success: function(data) {
                        $(self.options.child_ticket_agent)
                            .html(data);
                        $(self.options.child_ticket_agent).select2('val', 'none');
                        if (self.options.selected_agent.dom_ele != undefined) {
                            self.options.selected_agent.dom_ele.select2().val(self.options.selected_agent.sel_val).trigger('change');
                            self.options.selected_agent = {};
                        }
                    }
                });
            });
            $('#child_ticket_status').live('change', function() {
                var required_closure_elements = $("#child_ticket .required_closure");
                if (required_closure_elements.length == 0)
                    return
                var ticket_status = $('#child_ticket_status option:selected').val();
                if (ticket_status === "5" || ticket_status === "4") {
                    required_closure_elements.each(function() {
                        element = $(this)
                        if (element.prop("type") == "checkbox")
                            element.prev().remove()
                        element.siblings('label').find('.required_star').remove();
                        element.addClass('required').siblings('label').append('<span class="required_star">*</span>');
                    })
                } else {
                    required_closure_elements.each(function() {
                        element = $(this)
                        element.removeClass('required');
                        element.siblings('label.error').remove();
                        element.siblings('label').find('.required_star').remove();
                        if (element.prop("type") == "checkbox" && element.prev().attr('name') != element.attr('name')) {
                            var hidden_checkbox_input = FactoryUI.hidden(element.attr('name'), "0")
                            element.before(hidden_checkbox_input)
                            element.parent().siblings('label.error').remove()
                        }
                    })
                }
            });
            $(self.options.parent_delete).live('click', function(e) {
                $(this).parents('li.list_element').prev('input').remove();
                $(this).parents('li.list_element').remove();
            });
            // Overriding Freshdialog to submit first form
            $(self.options.child_form).live('submit', function(e) {
                e.preventDefault();
            });
            $(self.options.child_ticket_submit).live('click', function(e) {
                e.preventDefault();
                self.check_req_data();
                var isChecked = $(self.options.copy_data_chkbx).prop('checked');
                var data = $("#child_ticket_overlay").data("freshdialog"),
                    _this = data.$dynamicTarget.find('form:visible');
                if (_this.valid() && !self.options.is_submit) {
                    self.options.is_submit = true;
                    if (data.options.submitLoading != "") data.$submitBtn.button('loading').attr('disabled', true);
                    _this.ajaxSubmit({
                        url: _this.attr('action'),
                        type: 'post',
                        success: function(response) {
                            if (response == '') {
                                var cust_error = $("<label id='child_ticket_deleted-error' class='error' for='child_ticket_email'>" + self.options.req_del_msg + "</label>");
                                data.$submitBtn.button('Save').text('Save').removeClass('disabled').attr('disabled', false);
                                $("#child_ticket_email").focus();
                                cust_error.insertAfter("#child_ticket_email");
                            } else if(response.indexOf("ERROR~~~")>-1){
                                var error_msg = response.replace("ERROR~~~","");
                                toastr.error(error_msg, "", {extendedTimeOut : 0, timeOut : 0 });
                                jQuery("input[type='file'][id*='_file']").attr("disabled", false);
                                self.options.is_submit = false;
                                data.$submitBtn.button('Save').text('Save').removeClass('disabled').attr('disabled', false);
                            } else if(response.indexOf("req_item_errors")>-1){
                                var error_json = JSON.parse($(response)[0].innerHTML);
                                toastr.error(error_json.req_item_errors, '', {extendedTimeOut: 0, timeOut: 0});
                            } else {
                                $('#related_incident_view').html(response);
                                data.$dynamicTarget.modal("hide");
                                update_related_ticket_count();
                            }
                        }
                    });
                }
            });
            $(self.options.copy_data_chkbx).change(function() {
                var isChecked = $(this).prop('checked');
                var _this = $(this);
                if (isChecked) {
                    _this.prop('disabled', true);
                    if (!self.options.is_data_cached)
                        self.get_data_to_cache();
                    else
                        self.map_parent_data();
                } else
                    self.reset_child_form();
                $("#child_ticket_ticket_type").select2('disable', true);
                $("#child_ticket .modal-body").scrollTop(0)
            });
            $(self.options.modal_dom).on('hide.bs.modal', function(e) {
                $(self.options.child_ticket_submit).text(I18n.t('js_translations.save')).removeClass('disabled').attr('disabled', false);
                self.options.is_data_cached = false;
                self.options.cached_parent_data = {};
                self.options.cached_dom_obj = null;
                $("#child_ticket .modal-body").scrollTop(0);
                setTimeout(function(){
                    self.reset_on_close();
                },1000);
            });
            $(self.options.modal_dom).on('show.bs.modal', function(e) {
                if (jQuery('.modal #child_overlay').length){
                  window.businessRulesChildTicketValidator = window.businessRulesValidator;
                  if(window.businessRulesChildTicketValidator){
                    window.businessRulesChildTicketValidator.init();
                  }
                }
            });
            $('body').on('click', self.options.custom_tags, function(e) {
                e.preventDefault();
                var cur_tag = $(this).parents('li.select2-search-choice').text().trim();
                var exist_tags = $('#helpdesk_tags').val();
                var separator = ",";
                var values = exist_tags.split(separator);
                for (var i = 0; i < values.length; i++) {
                    if (values[i] == cur_tag) {
                        values.splice(i, 1);
                        exist_tags = values.join(separator);
                    }
                }
                $('#helpdesk_tags').val(exist_tags);
                $(this).parents('li.select2-search-choice').remove();
            });
        },

        detach_events: function(){
            $(this.options.child_ticket_group).off('change');
            $(this.options.copy_data_chkbx).off('change');
            $(this.options.modal_dom).off('bs.modal');
            $(this.options.custom_tags).off('click');
        },

        check_req_data: function() {
            var _partial_list = $("#child_ticket_email").data('partialRequesterList');
            var req_email = $("#child_ticket #child_ticket_email").val().trim();
            var isPresent = false;
            if (_partial_list != undefined) {
                _partial_list.each(function(item) {
                    if (req_email == item.email && !isPresent) {
                        isPresent = true;
                    }
                });
                if (!isPresent)
                    $("#child_ticket #child_ticket_requester_id").val(null)
            }

        },
        get_data_to_cache: function() {
            var self = this;
            $(self.options.child_overlay).append($(self.options.loading_mask));
            $(self.options.child_overlay).find("#child_form").hide();
            $.ajax({
                type: 'GET',
                url: self.options.ajax_url,
                data: {
                    copy_parent: true
                },
                dataType: 'script',
                success: function(response) {
                    self.options.cached_parent_data = window.parent_tckt_data;
                    window.parent_tckt_data = null;
                    self.map_parent_data();
                    self.options.cached_dom_obj = $(self.options.child_form).find(self.options.parent_attch_cont).clone();
                    $('.copy_parent_load').remove();
                    $(self.options.child_overlay).find("#child_form").show();
                    $("#child_ticket_ticket_type").select2('disable', true);
                },
                error: function() {}
            });
        },
        map_parent_data: function() {
            var self = this;
            var child_form = '#NewChildTicket ',
                parent_delete = '#NewChildTicket .attachment_list .list_element a.delete';
            self.remove_closure_warning();
            $(self.options.child_form).find(self.options.child_tags).siblings('.select2-container').children('ul').find("li:not('.select2-search-field')").remove();
            $(self.options.child_form).find(self.options.child_cmdb_ci).siblings('.select2-container').children('ul').find("li:not('.select2-search-field')").remove();
            $(self.options.child_form).find(self.options.child_tags).val('');
            $(self.options.child_form).find(self.options.child_attach_val).val('');
            $(self.options.child_form).find('label.error').hide();
            $.each(self.options.cached_parent_data, function(key, cur_obj) {
                switch (cur_obj.dom_type) {
                    case 'requester':
                        var $requesterInputField = $(child_form + self.options.modal_dom + '_email');
                        $(self.options.child_requester).val(cur_obj.requester_id);
                        $requesterInputField.val(cur_obj.val);
                        //added for onlySuggestedRequester validator to restrict agent from adding new requester during ticket creation
                        if($requesterInputField.data('canNotAddRequester')) {
                            $requesterInputField.data('requester', cur_obj.val);
                        }
                        break;
                    case 'number':
                    case 'decimal':
                    case 'text':
                        if (key == 'cmdb_config_item_user' && cur_obj.val != null) {
                            $.each(cur_obj.val, function(_i, _e) {
                                self.options.cached_child_ci.push({
                                    'id': _e.ci_id,
                                    'text': _e.val
                                });
                            });
                            self.init_ci_list();
                        } else
                            $(child_form + 'input[id*=' + key + ']').val(cur_obj.val);
                        break;
                    case 'paragraph':
                        var paragraph = $(child_form + 'textarea[id*=' + key + ']');

                        paragraph.val(cur_obj.val).trigger('change');

                        if(paragraph.hasClass('para-mini')) {
                            paragraph.parent().find('.current-count').text(cur_obj.val ? cur_obj.val.length : 0);
                        }
                        break;
                    case 'html_paragraph':
                        $(child_form + 'textarea[id*=' + key + ']').redactor().setCode(cur_obj.val);
                        break;
                    case 'dropdown':
                        $(child_form + 'select[data-domhelper-name=' + key + ']').val(cur_obj.val).trigger('change');
                        break;
                    case 'dropdown_blank':
                        if (key == 'responder_id') {
                            self.options.selected_agent.dom_ele = $(child_form + 'select[id*=' + key + ']');
                            self.options.selected_agent.sel_val = cur_obj.val;
                        }
                        var ele = $(child_form + '[data-domhelper-name=' + key + ']');
                        if(ele.is("input") && cur_obj.picklist_id){
                            ele.data("id", cur_obj.child_exist ? (cur_obj.picklist_id || "") : "0");
                            ele.val("").data("default-value", "");
                            ele.data("child", cur_obj.child_exist).val(cur_obj.val).trigger("change");
                        }else if(ele.hasClass("multiple")){
                            setTimeout(function(){
                                if(ele.hasClass('location_lookup')){
                                    jQuery.each(cur_obj.val, function(index, entry){
                                        entry.text = entry.value;
                                    })
                                }
                                ele.select2("data", cur_obj.val);
                            }, 500);
                        }else if($(ele).parent().hasClass('dynamic_lookup') && cur_obj.val) {
                            ele.val(cur_obj.val.id).trigger('change');
                            ele.prev().find('.select2-choice').removeClass('select2-default');
                            ele.prev().find('.select2-chosen').text(cur_obj.val.value);
                        }else if($(ele).parent().hasClass('custom_lookup') && cur_obj.val) {
                            ele.select2().val(cur_obj.val.id).trigger('change');
                        }else if(ele.is("select")){
                            ele.val(cur_obj.val).trigger('change');
                        }
                        break;
                    case 'checkbox':
                        $(child_form + 'input[id*=' + key + ']').prop('checked', cur_obj.val);
                        break;
                    case 'cc_emails':
                        var existCCMail = cur_obj.val;
                        if (existCCMail.length > 0)
                            $('#cc_emails_sec').show();
                        var autoComp = window.cc_auto_com;
                        if (autoComp != null && autoComp != undefined) {
                            var exist_sep = autoComp.options.separatorRegEx;
                            autoComp.options.separatorRegEx = '';
                            $.each(existCCMail, function(mailInd, mailID) {
                                autoComp.addEntry(mailID, mailID)
                            });
                            autoComp.options.separatorRegEx = exist_sep;
                        }
                        break;
                    case 'tags':
                        var tagEle, tagVal = [],
                            tag_cont = 'li.default_tags ul.select2-choices .select2-search-field';
                        $.each(cur_obj.val, function(i, entry) {
                            tagEle = $("<li class='select2-search-choice'><div>" + entry + "</div><a href='#' onclick='return false;' class='select2-search-choice-close custom_close' tabindex='-1'></a></li>");
                            tagEle.insertBefore(tag_cont);
                            tagVal.push(entry);
                        });
                        $('#helpdesk_tags').val(tagVal);
                        break;
                    case 'date':
                        if (cur_obj.val != null) {
                            var isTimeAvailable = $(child_form + 'input[id*=' + key + '_time]').length>0;
                            if(isTimeAvailable){
                                var date_val = ItilUtil.getDateOrTime(cur_obj.val, false);
                                var time_val = ItilUtil.getDateOrTime(cur_obj.val, true);
                                $(child_form + 'input[id*=' + key + '_date]').val(date_val).trigger('change');
                                $(child_form + 'input[id*=' + key + '_time]').val(time_val).trigger('change');
                            }else{
                                var date_val = moment(cur_obj.val).format(getDateFormat('datetime_placeholder'));
                                $(child_form + 'input[id*=' + key + '_date]').val(date_val).trigger('change');
                            }
                        }
                        break;
                    default:
                        break;
                }
            });
            $("#child_ticket .modal-body").scrollTop(0)
            if (self.options.is_data_cached)
                self.append_cached_dom();
            $(self.options.copy_data_chkbx).prop('disabled', false);
            self.options.is_data_cached = true;

            setTimeout(function() {
                $(parent_delete).each(function(i, del_ele) {
                    $(this).attr('onclick', '');
                })
            }, 500);
        },

        append_cached_dom: function() {
            var self = this;
            $(self.options.attach_cont).append($(self.options.cached_dom_obj).clone());
        },
        reset_on_close: function() {
            var self = this;
            $(self.options.copy_data_chkbx).prop('checked', false).trigger('change');
            window.businessRulesChildTicketValidator = null;
            // handled for business rules, since the form validator values are altered.
            window.businessRulesFormValidator = window.businessRulesValidator;
            if (window.businessRulesFormValidator){
                window.businessRulesFormValidator.init();
            }
            if(self.options.detach_events){
                self.detach_events();
            }
        },
        reset_child_form: function() {
            var self = this;
            self.options.is_submit = false;
            $('#cc_emails_sec').hide();
            $(self.options.child_form).find('label.error').hide();
            $(self.options.child_form)[0].reset();
            $(self.options.child_requester).val(null);
            self.options.cached_child_ci = [];
            self.init_ci_list();
            if(self.options.detach_events){
                self.detach_events();
                $('#child_ticket_workspace_id').select2('val', self.options.workspace_id).trigger('change');
            }
            $(self.options.child_form).find('select:not(#child_ticket_workspace_id)').select2().val(null).trigger('change');
            $(self.options.child_form).find('input.select2').data({"default-id":"","default-value":""}).val(null).trigger('change');
            $(self.options.child_form).find('#child_ticket_ticket_body_attributes_description_html').redactor().setCode(' ');
            $(self.options.child_form).find('input.date').val(self.options.cached_agent_date_time.date_val).trigger('change');
            $(self.options.child_form).find('input.time_input').val(self.options.cached_agent_date_time.time_val).trigger('change');
            $(self.options.child_form).find(self.options.attach_cont).find('#ticket-container .item').remove();
            $(self.options.child_form).find(self.options.attach_cont).find('.attachments-wrap').remove();
            $(self.options.child_form).find(self.options.attach_cont).find(".attach_file input[id*='ticket_file']:not(.original_input)").remove();
            $(self.options.child_form).find(self.options.attach_cont).find(".attach_file .filename").text("No files Selected");
            $(self.options.child_form).find(self.options.child_tags).siblings('.select2-container').children('ul').find("li:not('.select2-search-field')").remove();
            $(self.options.child_form).find(self.options.child_tags).val('');
            $(self.options.child_form).find(self.options.child_attach_val).val('');
            $(self.options.child_form).find('.dynamic_lookup').find('.select2-chosen').text('');
            $(self.options.child_form).find('.custom_multi_lookup').find('input').select2("data", []);
            var cur_mails = $(self.options.child_form).find(self.options.cc_emails).find('li.choice');
            var autoComp = window.cc_auto_com;
            if (autoComp != null && autoComp != undefined) {
                $.each(cur_mails, function(ind, dom_ele) {
                    autoComp.removeEntry(dom_ele);
                });
            }
            $("#child_ticket .modal-body").scrollTop(0)
            self.remove_closure_warning();
            $("#child_ticket_ticket_type").select2('disable', true);
            $("body").css("overflow", "scroll");
        },
        populate_department: function(user_id) {
            $.ajax({
                url: "/itil/departments/user_departments",
                data: {
                    id: user_id
                },
                dataType: "json",
                success: function(data) {
                    $("#child_ticket_department_id").select2().val(data[0].id).trigger('change');
                }
            })
        },
        remove_closure_warning: function() {
            var required_closure_elements = $("#child_ticket .required_closure");
            if (required_closure_elements.length == 0)
                return
            required_closure_elements.each(function() {
                element = $(this)
                element.removeClass('required');
                element.siblings('label.error').remove();
                element.siblings('label').find('.required_star').remove();
                if (element.prop("type") == "checkbox" && element.prev().attr('name') != element.attr('name')) {
                    var hidden_checkbox_input = FactoryUI.hidden(element.attr('name'), "0")
                    element.before(hidden_checkbox_input)
                    element.parent().siblings('label.error').remove()
                }
            })
        },
        init_tags: function() {
            var new_term,
                self = this;
            $(self.options.child_form).find(self.options.child_tags).select2({
                tags: true,
                multiple: true,
                ajax: {
                    url: '/search/autocomplete/tags',
                    dataType: "json",
                    data: function(term, page) {
                        new_term = term;
                        return {
                            q: term
                        };
                    },
                    results: function(data, page) {
                        var tag_data = [];
                        var new_obj = {};
                        new_obj.text = new_term;
                        new_obj.id = new_term;
                        tag_data.push(new_obj);
                        $.each(data.results, function(i, entry) {
                            entry.text = entry.value;
                            entry.id = entry.value;
                            tag_data.push(entry);
                        });
                        return {
                            results: tag_data
                        };
                    }
                },
                createSearchChoice: function(term, data) {
                    return term;
                },
            });
        },
        init_req_email: function() {
            var self = this;
            window.req_email_auto.options.afterUpdateElement = function(element, choice) {
                var _partial_list = $("#child_ticket_email").data('partialRequesterList');
                _partial_list.each(function(item) {
                    if (element.value == item.details) {
                        $(self.options.child_requester).val(item.id);
                        $('#child_ticket_email').blur().focus();
                        if ($("#child_ticket_department_id").length > 0) {
                            self.populate_department(item.id);
                        }
                    }
                });
            }
        },
        init_ci_list: function() {
            var self = this;
            $(self.options.child_cmdb_ci).select2('destroy');
            $(self.options.child_cmdb_ci).select2({
                minimumInputLength: 2,
                multiple: true,
                allowClear: true,
                tags: true,
                data: [],
                initSelection: function(element, callback) {
                    callback(self.options.cached_child_ci);
                },
                ajax: {
                    url: "/cmdb/items/autocomplete",
                    dataType: 'json',
                    data: function(term) {
                        return {
                            q: term,
                        };
                    },
                    results: function(data) {
                        var results = [];
                        jQuery.each(data.results, function(i, item) {
                            results.push({
                                id: item.id,
                                name: item.name,
                                text: item.name
                            });
                        });
                        return {
                            results: results
                        }

                    }
                },
                formatInputTooShort: function(input, min) {
                    return "Please type " + min + " or more letters";
                },
                formatSelectionTooBig: function(limit) {
                    return "You can only select " + limit + " CI" + (limit == 1 ? "" : "s");
                }
            }).select2('val', []);
        }
    }
})(window.jQuery);

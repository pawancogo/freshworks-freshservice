# frozen_string_literal: true
module ClosureRulesErrorsHelper

    ERROR_TYPE = {  
        toastr_with_links: { links: true , toastr: true},
        toastr_without_links: { links: false , toastr: true},
        apiv2_errors: { links: false , toastr: false}
    }.freeze

    def validate_closure_rules_for_ember(obj, params_hsh)
      return if params_hsh[:status].blank?
      obj.status = params_hsh[:status]
      obj.closure_rules_validation(obj)
      obj.skip_closure_rules = true
      return if obj.errors[:closure_rules].blank?

      @response_data = construct_closure_rules_error(obj, :private_api_errors)
      # clean up when decorate_views is removed
      @errors = true
      render "/response", status: :bad_request
    end

    def construct_closure_rules_error(model_obj, type_of_error)
        error_msg_arrofhash = model_obj.errors[:closure_rules].dup
        model_obj.errors.delete(:closure_rules)
        if type_of_error == :mobile
            construct_message_for_mobile(error_msg_arrofhash)
        elsif type_of_error == :private_api_errors
            ErrorHelper.construct_error_message_for_private_api(:violated_closure_rules, ErrorConstants::ERROR_MESSAGES[:violated_closure_rules], error_msg_arrofhash)
        else
            return "" if error_msg_arrofhash.blank?
            construct_message(error_msg_arrofhash,ERROR_TYPE[type_of_error][:toastr],ERROR_TYPE[type_of_error][:links],model_obj)
        end
    end

private

    def construct_message_for_mobile(error_msg_arrofhash)
        error_msg = Array.new
        error_msg_arrofhash.each do |err|
            err.each do |title, msg|
                current_msg = Hash.new
                current_msg["error_type"] = title
                current_msg["error_value"] = msg
                error_msg.push(current_msg)
            end
        end
        error_msg
    end

    def construct_message(error_msg_arrofhash,toastr,links,model_obj)
        links_id = {
            check_ticket_time_tracker:              "time_sheets_link",
            check_ticket_incompleted_tasks:         "tasks_link",
            check_child_tickets_closed:             "related_tickets_link",
            check_child_tickets_closed_or_resolved: "related_tickets_link",
            check_problem_time_tracker:             "problem_time_sheets_link",
            check_incident_closed:                  "related_incident_link",
            check_incident_closed_or_resolved:      "related_incident_link",
            check_problem_incompleted_tasks:        "task_link",
            check_workaround_or_solution_added:     "workaround_solution_link",
            check_analysis_completed:               "analysis_link",
            check_ticket_resolution:                "resolution_notes_link",
            check_post_incident_report_is_published: "post_incident_report_link"
        }
        error_msg = "".dup
        if toastr
            if model_obj.is_a?(Helpdesk::Ticket)
                module_link = Rails.application.routes.url_helpers.helpdesk_ticket_path(model_obj)
                module_link_msg = I18n.t('helpdesk.flash.open_ticket')
                status_name = Helpdesk::TicketStatus.status_names_by_key(Account.current)[model_obj.status].downcase
                error_msg << "<div>#{I18n.t("closure_rules.ticket_errors.ticket_closure_statement", status: status_name)}<ul class = \"closure_rules_toastr_list\">".html_safe
            else
                module_link = Rails.application.routes.url_helpers.itil_problem_path(model_obj)
                module_link_msg = I18n.t('itil.problem.flash.open_problem')
                error_msg << "<div class='prb-toaster'>#{I18n.t("closure_rules.problem_errors.problem_closure_statement", status: "closed")}<ul class = \"closure_rules_toastr_list\">".html_safe
            end
        end
        error_msg_arrofhash.each_with_index do |err, index|
            err.each do |title, msg|
                if toastr
                    error_msg += index == 0 ? "<li class = \"pt5\">".html_safe : "<li class = \"more_closure_errors hide pt5\">".html_safe
                    error_msg << "<a href=\"javascript:void(0)\" id=\"#{links_id[title.to_sym]}\">".html_safe if links
                end
                error_msg << msg
                error_msg << "</a>".html_safe if links
                error_msg << "</li>".html_safe if toastr
            end
        end
        if toastr
            error_msg << "</ul>".html_safe
                if error_msg_arrofhash.size > 1
                    error_msg << "<div class = \"pt5\" id=\"view_more_closure_errors\"><a href=\"javascript:void(0)\">#{I18n.t("closure_rules.view_more")}</a></div>".html_safe
                    error_msg << "<div class = \"more_closure_errors hide pt5\"><a href = #{module_link} target=\"_blank\">#{module_link_msg}</a></div>".html_safe unless links
                else
                    error_msg << "<div class = \"pt5\"><a href = #{module_link} target=\"_blank\">#{module_link_msg}</a></div>".html_safe unless links
                end
        end
        error_msg << "</div>".html_safe if toastr
        error_msg
    end

end

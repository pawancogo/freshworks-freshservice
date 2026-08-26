# frozen_string_literal: true
module Admin
  module EmployeeOffboardingHelper
    include FormService::EmpOnboardingControllerMethods
    include Offboarding::Constants
    SCOPER_MAPPER = { initiator_form_active: 'scoper', asset_form_active: 'asset_scoper', software_form_active: 'software_scoper' }
    TICKET_CREATION_CONSTANTS = [:asset_ticket_creation, :software_ticket_creation]
    FORM_CONSTANTS = [:active_stakeholder_id]

    def retrieve_parsed_params(field_params, class_name)
      form_params = {}
      form_params[:fields] = field_params.delete_if { |field| field['id'.freeze].nil? && field['action'.freeze] == 'delete'.freeze }
      form_params[:fields].each.with_index(1) do |field_param, field_position|
        if class_name == ServiceFormField && field_param.dig('field_options', 'isSection')&.to_bool == true
          field_param['fields'].each.with_index(1) do |sub_section_field, sub_section_field_position|
            parse_field_param(sub_section_field, sub_section_field_position, class_name)
          end
        end
        parse_field_param(field_param, field_position, class_name)
      end
      form_params
    end

    def feature_name
      :offboarding
    end

    def get_agent_group_options(account)
      account.groups_from_cache.collect { |f| [f.name, f.id] }
    end

    def construct_response(templates = current_account.offboarding_templates.reload, ticket_heirarchy = {}, response = {})
      templates.each do |template|
        template_id, parent_template_id = template.id, template.parent_template_id
        response[template_id.to_s] = template
        ticket_heirarchy[template_id.to_s] = [] if ticket_heirarchy[template_id.to_s].blank?
        ticket_heirarchy[parent_template_id.to_s] = (ticket_heirarchy.dig(parent_template_id.to_s).present? ? ticket_heirarchy[parent_template_id.to_s].append(template_id) : [template_id]) if parent_template_id.present? && !PARENT_TEMPLATE_ID.include?(parent_template_id)
      end
      return ticket_heirarchy, response
    end

    def get_predecessor_tickets(current_template = nil)
      predecessor_tkts = []
      if current_template.present?
        @skip_template = [current_template.id]
        ticket_heirarchy = construct_response.first
        get_skip_template(ticket_heirarchy, current_template.id)
        @skip_template.flatten!
      end
      sql_condition = "id not in (#{@skip_template&.join(',')}) and " if @skip_template.present?
      current_account.offboarding_templates.where("#{sql_condition.to_s} (parent_template_id != 1 or parent_template_id is null)").each do |template|
        next if template.asset_template? || template.software_template?
        predecessor_tkts << { id: template.id, name: template.name, group_id: template.template_data.dig(:custom_data, :group_id) }
      end
      predecessor_tkts
    end

    def get_skip_template(ticket_heirarchy, predecessor_template)
      ticket_heirarchy[predecessor_template.to_s].each do |successor_template_id|
        return @skip_template if @skip_template.include?(successor_template_id)
        get_skip_template(ticket_heirarchy, successor_template_id) if ticket_heirarchy[successor_template_id.to_s].present?
        @skip_template << successor_template_id
      end
      @skip_template
    end

    def success_response(response_code: :ok)
      render '/json_response', status: response_code
    end

    def error_response(response_code: :unprocessable_entity)
      render '/json_response', status: response_code
    end

    def offboarding_requests
      current_account.offboarding_requests
    end

    def data_will_change
      scoper.form_data_will_change!
    end

    def create_update_params
      Hash.new.tap do |actor_hash|
        ACTOR_INPUT_FIELDS.each do |elem|
          actor_hash[elem] = parse_params[elem]
        end
        actor_hash[:actor_id] = parse_params[:new_actor_id] || destroy_params[:actor_id]
        actor_hash[:fields] = @form_params[:fields] if @form_params.present?
      end
    end

    def destroy_params
      { actor_id: params[:id].to_i }
    end

    def form_update_params
      destroy_params.merge({fields: @form_params[:fields] })
    end

    def custom_sanitize_params(array_of_fields, sanitizer = RailsFullSanitizer)
      array_of_fields.each do |field|
        params[field] = sanitizer.sanitize(params[field]) if params.dig(field)
      end
    end

    def valid_eof_setup?
      render_request_error(:inaccessible_api, 404) if scoper.active_users.blank?
    end

    def active_asset_user
      current_account.offboarding_asset_form.active_users.find { |actor| actor[:id] != INITIATOR }&.fetch(:id, nil)
    end

    def active_sw_user
      current_account.offboarding_software_form.active_users.find { |actor| actor[:id] != INITIATOR }&.fetch(:id, nil)
    end

    def push_field_info(options, field_type, field_info)
      @form_config[:fields][options[:actor_id]][field_type].push(field_info)
    end

    def build_field_info(options)
      { label: options[:label], type: options[:type], value: options[:key], field_attr: options[:field_attr] }
    end

    def process_field_label(value)
      return true if value =~ /^cf/ || value =~ /^msf/ || previous_default_field.include?(value) || actor_field?(value)
      false
    end

    def process_forms(form, type, asset_sw_tkt_flag = nil, active_stakeholder = nil)
      active_stakeholder = (current_account.employee_offboarding_form.eof_ticket_flag(:active_stakeholder_id) == INITIATOR) ? INITIATOR : active_stakeholder
      # To maintain active actor info for all forms for response
      return if asset_sw_tkt_flag.present? && !current_account.employee_offboarding_form.eof_ticket_flag(asset_sw_tkt_flag) # Only if the asset/sw flag is enabled
      form.fields.each do |actor_fields|
        sanitize_actor_fields(actor_fields, asset_sw_tkt_flag, active_stakeholder, type)
      end
    end

    def construct_nested_field(nested_field, nested_key, nf_field_attr, choices)
      { label: nested_field.label, type: nested_field.type, value: nested_key.to_s.concat(".#{nested_field.id}"), field_attr: nf_field_attr, choices: choices }
    end
  end
end

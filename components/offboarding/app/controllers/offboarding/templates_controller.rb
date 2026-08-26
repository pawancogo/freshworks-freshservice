# frozen_string_literal: true
module Offboarding
  class TemplatesController < Offboarding::ApplicationController
    include Admin::EmployeeOffboardingHelper
    include Constants
    skip_before_action :load_object, :build_object
    before_action { |c| c.requires_feature :offboarding }
    before_action :log_and_store_cname_params, only: [:create, :update]
    before_action :load_item, only: [:edit, :update, :destroy]
    before_action :load_forms, :load_form_config, only: [:new, :edit]
    before_action :validate_field_ids, only: [:create, :update]
    before_action :build_item, only: [:create]
    before_action :check_asset_software_template, only: [:destroy]

    def new
      json_response({ actor_data: @actor_data, form_config: @form_config, custom_fields: fetch_fields, predecessor_tickets: get_predecessor_tickets })
    end

    def edit
      response = { template: @item, form_config: @form_config, custom_fields: fetch_fields }
      status_id = @item.template_data.dig('status')
      response[:actor_data] = @actor_data
      response[:workspace_id] = @item.template_data.dig('custom_data', 'workspace_id')
      response[:current_status] = status_id if status_id.present?
      response[:predecessor_tickets] = get_predecessor_tickets(@item)
      json_response(response)
    end

    def index
      ticket_heirarchy, template = construct_response(current_account.offboarding_templates)
      response = { ticket_heirarchy: ticket_heirarchy, template: template }
      response.merge!({ workspaces: WorkspaceBlueprint.render_as_hash(current_account.workspaces.active_workspaces.visible, { view: :eob_eof_workspace_dropdown }) })
      json_response(response)
    end

    def create
      response = @item.save ? { template_id: @item.id } : { errors: @item.errors }
      response[:ticket_heirarchy], response[:template] = construct_response if response[:errors].blank?
      json_response(response)
    end

    def update
      response = @item.update(params[nscname]) ? { template_id: @item.id } : { errors: @item.errors }
      response[:ticket_heirarchy], response[:template] = construct_response if response[:errors].blank?
      json_response(response)
    end

    def destroy
      response = @item.destroy ? { success: true } : { errors: @item.errors }
      response[:ticket_heirarchy], response[:template] = construct_response if response[:errors].blank?
      json_response(response)
    end

    private

    def log_and_store_cname_params
      Rails.logger.info("All params from Offboarding Templates controller #{action_name}: #{params[nscname]}")
      key = Redis::RedisKeys.key(:offboarding_templates_controller_params, action_name)
      BaseRedis.sadd(key, params[nscname]&.keys)
    end

    def load_item
      @item = scoper.find(params[:id])
    end

    def build_item
      @item = scoper.new
      @item.attributes = params[nscname]
    end

    def form_ws_groups(workspace_ids)
      current_account.groups_from_cache.group_by(&:workspace_id).slice(*workspace_ids)
    end

    def load_form_config
      @form_config = { fields: {} }
      @actor_data = {}
      actor_data(@asset_form)
      process_offboarding_form
      @form_config.merge!(has_section_fields: section_field_exists?)
      unresolved_statuses = Helpdesk::TicketStatus.unresolved_statuses(current_account)
      ticket_statuses = []
      current_account.ticket_status_values_from_cache.each_with_object([]) do |st, ret|
        if unresolved_statuses.include?(st.status_id) && !st.deleted?
          ret = { name: CGI.unescapeHTML(Helpdesk::TicketStatus.translate_status_name(st, 'name')), value: st.status_id, sla: !st.stop_sla_timer }
          ticket_statuses << ret
        end
      end
      @form_config[:ticket_statuses] = ticket_statuses
      @form_config
    end

    def process_offboarding_form
      process_forms(@of_form, 'initiator_fields')
      process_forms(@asset_form, 'asset', :asset_ticket_creation, active_asset_user) if Account.current.offboarding_asset_form.active
      process_forms(@sw_form, 'software', :software_ticket_creation, active_sw_user) if Account.current.offboarding_software_form.active
    end

    def sanitize_actor_fields(actor_fields, asset_sw_tkt_flag, active_stakeholder, category_prefix)
      actor_fields.fields.each do |field|
        # Sanitize fields based on initiator and 2nd stakeholder. Since we have default asset/sw fields and asset common fields which belongs to 2nd stakeholder
        next if field.deleted
        if asset_sw_tkt_flag.present?
          next if active_stakeholder != field.field_class.sub('actor_', '').to_i # Skipping other actor fields

          category = field.editable ? "#{category_prefix}_common" : category_prefix
          individual_field_hash(field.field_class.sub('actor_', '').to_i, field.label, category, field)
        else
          individual_field_hash(field.field_class.sub('actor_', '').to_i, field.label, category_prefix, field)
        end
      end
    end

    def validate_field_ids
      params[nscname][:template_data][:field_data] ||= []
      rem_field_ids = params[nscname][:template_data][:field_data] - form_data[:fields].keys
      params[nscname][:template_data][:field_data] -= rem_field_ids
    end

    def previous_default_field
      %w[employee_name doj employee_email_address reporting_manager department_name]
    end

    def actor_field?(name)
      name.gsub('actor_', '').to_i != 0
    end

    def fetch_fields
      @of_form.fetch_fields
    end

    def form_data
      load_forms
      @asset_form_data ||= @asset_form.form_data
      @sw_form_data ||= @sw_form.form_data
      @of_form_data ||= @of_form.form_data
    end

    def load_forms
      @asset_form ||= current_account.offboarding_asset_form
      @sw_form ||= current_account.offboarding_software_form
      @of_form ||= current_account.employee_offboarding_form
    end

    def scoper
      current_account.offboarding_templates
    end

    def nscname
      :template
    end

    def validate_params
      return {} if params[nscname].blank?
      whitelisted = params.require(nscname).permit(:name, :parent_template_id, template_data: {})
      params[nscname] = whitelisted
    end

    def section_field_exists?(has_section_field = false)
      has_section_field = @of_form.section_fields? || @asset_form.section_fields? || @sw_form.section_fields?
      has_section_field
    end

    def json_response(response_hash, status = :ok)
      @json_response = response_hash.to_json
      success_response(response_code: status)
    end

    def individual_field_hash(key, val, field_type, field = nil, nested = false)
      options = initialize_field_options(key, val, field)
      @form_config[:fields][options[:actor_id]] ||= {}
      @form_config[:fields][options[:actor_id]][field_type] ||= []
      update_form_config(field, options, field_type, nested)
    end

    def initialize_field_options(key, val, field)
      {
        actor_id: key.is_a?(Integer) ? key.to_s : key.split('.')[0],
        key: "#{key}.#{field.id}",
        field_attr: field.field_options['date_only'] ? 'date_only' : nil,
        type: field.type,
        label: val.is_a?(String) ? val : process_field_label(val[2]) ? val[0] : I18n.t("js_translations.employee_offboarding.default_fields.#{val[2]}")
      }
    end

    def update_form_config(field, options, field_type, nested)
      if field && !field.field_options['dependent'] && field.fields.present?
        field_info = build_field_info(options)
        field_info[:unmapped_choices] = field.choices.map { |choice| choice.value if choice.dependent_ids.blank? }.compact
        process_section_fields(field, field_info)
        push_field_info(options, field_type, field_info)
      elsif !nested
        field_info = build_field_info(options)
        push_field_info(options, field_type, field_info)
      end
    end

    def process_section_fields(section_field, field_info)
      section_field.fields.each do |nested_field|
        next if nested_field.deleted
        nested_key = nested_field.field_class&.sub('actor_', '')&.to_i || nested_field.actor_id
        nf_field_attr = 'date_only' if nested_field.field_options['date_only']
        choices = section_field.choices.map { |key| key.value if key.dependent_ids[:field]&.include?(nested_field.id) }.compact
        nested_field_info = construct_nested_field(nested_field, nested_key, nf_field_attr, choices)
        field_info[:nested_fields] ||= []
        field_info[:nested_fields] << nested_field_info
      end
    end

    def check_asset_software_template
      access_denied if Offboarding::Constants::SPECIAL_TEMPLATES.include?(@item.template_data.dig(:custom_data, :type)&.to_sym)
    end

    def actor_data(form)
      form.form_data[:actors].each do |actor|
        @actor_data[actor[:id].to_s] = actor[:name] if actor[:active]
      end
    end
  end
end

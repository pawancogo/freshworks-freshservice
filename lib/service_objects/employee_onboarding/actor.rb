# frozen_string_literal: true
module ServiceObjects::EmployeeOnboarding
  class Actor < ServiceObjects::ApplicationService
    include FormService::EmpOnboardingControllerMethods
    include LookupFields::FieldConstructionMethods
    attr_accessor :service_form
    attr_reader :id

    def initialize(form: Account.current.employee_onboarding_form, params: nil)
      @service_form = form
      @eob_params = params.to_h.with_indifferent_access
      @id = params[:actor_id].to_i
      @field = nil
      @form = nil
      @error = nil
    end

    def info
      service_form.actors_from_cache.detect { |actor| actor[:id] == id }
    end

    # Getter. active attr is not used, since only active actors are available in cache
    [:name, :internal, :visible_initiator_fields].each do |elem|
      define_method(elem) do
        info[elem]
      end
    end

    # delta handling. Can be moved to above getters in next deployment
    def items_visible
      info.fetch(:items_visible, info[:internal])
    end

    def actor_create
      create_actor_fserv
      return false unless success?
      transaction do
        create_actor_fservice
      end
      success?
    end

    def actor_update
      update_actor_fserv
      return false unless success?
      transaction do
        update_actor_fservice
      end
      success?
    end

    def actor_delete
      delete_actor_fserv
      return false unless success?
      transaction do
        delete_actor_fservice
       end
    end

    def form_update
      @form = load_form
      return if handle_duplicate_initiator_field
      return unless check_lookup_validation && multi_select_limit_validation
      switch_fields unless non_initiator?
      update_individual_field
      return unless success?
      transaction do # here we skipped the initiator_sync coz we are updating only one form here. So, incase of initiator form id will be passed
        service_form.after_commit_callbacks(id, false)
      end
       success?
    end

    def errors
      @error
    end

    def success?
      @error.blank?
    end

    private

    def load_form # only the root level fields are available
      service_form.actor_form(id)
    end

    def load_field # here load fields only take fields from initiator form
      service_form.actor_form.active_fields.detect { |field| field if field.name.eql?("actor_#{id}") }
    end

    def load_fields_json
      @form = service_form
      @field = fields_as_json
    end

    def add_section_field
      @field << build_field({type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], field_class: 'employee_onboarding_form'})
    end

    def add_initiator_field
      options = construct_lookup_field_options({internal: true})
      @field.each { |f|  f['fields'] << build_field({type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_options: options, parent_id: f['id'], column_name: "actor_#{id}"}) if f['name'].eql?("actor_#{INITIATOR}") }
    end

    def delete_section_field
      @field.delete_if { |f| f['name'].eql?("actor_#{id}") }
    end

    def delete_initiator_field
      @field.find { |f|  f['name'].eql?('actor_1') }['fields'].delete_if { |f| f['name'].eql?("actor_#{id}") }
    end

    def destroy_kits
      service_form.account.onboarding_kits.where(actor_id: id).delete_all
    end

    def rename_form
      @form ||= load_form
      @form.label = @eob_params[:name] if @form
    end

    def rename_field
      @field = load_field
      @field.label = @eob_params[:name] if @field
    end

    def name_changed?
      @form = load_form
      @form.label != @eob_params[:name]
    end

    def non_initiator?
      id != INITIATOR
    end

    def handle_duplicate_initiator_field
      initiator_name = service_form.actors_from_cache.find { |f| f[:id].eql?(INITIATOR) }[:name]
      @error = [{field: 'duplicate_field_label', message: I18n.t('activerecord.errors.messages.duplicate_field')}] and return true if initiator_fields_label_check(@eob_params[:fields], initiator_name)
    end

    def initiator_fields_label_check(fields, initiator_name)
      return false unless fields

      fields.each do |field|
        return true if field_valid?(field, initiator_name)
        return true if section_or_dependent_field?(field) && initiator_fields_label_check(field.with_indifferent_access['fields'], initiator_name)
      end

      false
    end

    def field_valid?(field, initiator_name)
      return false if field.with_indifferent_access[:name] == "actor_#{id}" || field.with_indifferent_access[:deleted] == true

      label_matches?(field, initiator_name) || custom_static_rich_text?(field, initiator_name)
    end

    def label_matches?(field, initiator_name)
      field.with_indifferent_access[:label] == initiator_name
    end

    def custom_static_rich_text?(field, initiator_name)
      field.with_indifferent_access[:type] == ServiceForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text] && field.with_indifferent_access[:field_options][:content_name] == initiator_name
    end

    def section_or_dependent_field?(field)
      field.with_indifferent_access.dig('field_options', 'isSection')&.to_bool || field.with_indifferent_access.dig('field_options', 'dependent')&.to_bool
    end

    def construct_actor
      Hash.new.tap do |actor_hash|
        actor_hash[:id] = id
        actor_hash[:name] = @eob_params[:name]
        actor_hash[:active] = true
        actor_hash[:internal] = @eob_params.fetch(:internal, true)
        if non_initiator?
          actor_hash[:visible_initiator_fields] = construct_visible_initiator_fields || []
          actor_hash[:items_visible] = construct_item_visibility
          actor_hash[:email_type] = available_email_constant
        end
      end
    end

    def update_params
      params = { name: @eob_params[:name]}
      params.merge!({visible_initiator_fields: construct_visible_initiator_fields, items_visible: construct_item_visibility }) if non_initiator?
      params
    end

    def change_internal_state(name, flag)
      service_form.form_data[:actors].find { |actor| actor[:id].eql?(name.gsub('actor_', '').to_i) }[:internal] = flag.to_bool
      service_form.update_columns(form_data: service_form.form_data)
    end

    def bulk_update_fields(destroy = false)
      begin
        service_form.bulk_update_fields({fields: @field}, destroy)
        record_error(service_form)
      rescue => e
        Rails.logger.info("Employee Onboarding Form save Exception -#{service_form.account_id} #{e.message} \n#{e.backtrace.join("\n\t")}")
        record_new_relic(e)
      end
    end

    def update_individual_field
      begin
        service_form.update_field @form.id, {fields: @eob_params[:fields]}
        record_error(@form)
      rescue => e
        Rails.logger.info("Employee Onboarding Form save Exception -#{service_form.account_id} #{e.message} \n#{e.backtrace.join("\n\t")}")
        record_new_relic(e)
      end
    end

    def record_error(attribute)
      return unless attribute.errors.messages.any?
      @error = error_message(attribute)
      Rails.logger.info("Employee Onboarding Form save Error - #{@error}")
    end

    def switch_fields
      new_fields = []
      @eob_params[:fields].each_with_object([])do |field, _result_array|
        next unless field.dig(:field_options, :internal)
        next if field[:field_options][:internal].eql?('true') && field[:type].eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint])
        next if field[:field_options][:internal].eql?('false') && field[:type].eql?(ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email])
        if field[:field_options][:internal].eql?('true')
          lookup_options = construct_lookup_field_options({internal: 'true'})
          field_construct_options = {type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_options: lookup_options}
        else
          field_construct_options = {field_options: { internal: 'false' }}
        end
        change_internal_state(field[:name], field[:field_options][:internal])
        field_construct_options.merge!({id: field[:id], name: field[:name], column_name: field[:name], label: field[:label], position: field[:position], placeholder: "Enter #{field[:label]}"})
        field_hard_delete field[:id]
        @eob_params[:fields].delete(field)
        new_fields << build_field(field_construct_options).except(:action)
      end
      @eob_params[:fields] += new_fields
    end

    def field_hard_delete(id)
      service_form.delete_field id
      service_form.reload
    end

    def check_lookup_validation
      populate_lookup_error and return false unless validate_lookup_field_creation(@eob_params, @form)
      true
    end

    def multi_select_limit_validation
      populate_lookup_error and return false if get_multi_select_field_count_from_params > MULTISELECT_FIELD_FORM_LIMIT || multi_select_fields.count > MULTISELECT_FIELD_FORM_LIMIT
      true
    end

    def get_multi_select_field_count_from_params
      @eob_params[:fields].select { |f| [ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]].include?(f[:type]) }&.count
    end

    def multi_select_fields
      load_form.active_fields.select { |field| field if field.multi_select_field? }
    end

    def populate_save_failure_error
      @error = [I18n.t('js_translations.employee_onboarding.save_failure')]
    end

    def populate_lookup_error
      @error = [I18n.t('js_translations.employee_onboarding.lookup_validation_failed')]
    end

    def transaction
       begin
        ActiveRecord::Base.transaction do
          yield
        end
      rescue => e # <- assuming all errors need to be logged
        Rails.logger.info("Employee Onboarding Exception #{e}")
        record_new_relic(e)
        populate_save_failure_error
      end
    end

    def record_new_relic(exception)
      NewRelic::Agent.notice_error(exception, {account: service_form.account_id })
      populate_save_failure_error
    end

    def error_message(obj)
      if obj.errors.messages.any?
        form_error = obj.errors.messages
        if form_error[:fields].present?
          error_messages = form_error[:fields].first.is_a?(String) ? JSON.parse(form_error[:fields].first) : [form_error[:fields].first]
        elsif form_error[:save].present?
          error_messages = handle_error_hash(form_error[:save])
        end
        error_messages = alter(error_messages)
      end
      error_messages
    end

    def handle_error_hash(form_error_fields)
      form_error_fields.collect { |h| h[:developerMessage] if h.is_a? Hash }
    end

    def alter(error_messages)
      error_messages.map! do |msg|
           if msg.to_s.include?('already exists in form'.freeze)
             msg.is_a?(Hash) ? msg[:duplicate_field_name].first : msg
           elsif msg.is_a?(String) && msg =~ /already exists/
             field_name = msg.split(/'/)[-2]
             custom_err = 'name_already_exists'
             error_field_label = construct_error_field_label(field_name)
             I18n.t("js_translations.employee_onboarding.errors.#{custom_err}", field_name: error_field_label)
           elsif msg.to_s.include?('Max custom fields reached'.freeze) # [{:cf_d6=>["Max custom fields reached"]}]
             "#{msg.keys.first.to_s.sub('cf_', '')} - #{msg.values.first.first}"
           else
             msg
           end
         end
      error_messages
    end

    def construct_error_field_label(field_name)
      field = @form.fields.detect { |f| f.id.blank? && f.name.eql?(field_name) }
      return field.field_options.dig('content_name') if field&.type == ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
      return field.label || field_name if field
      field_name
    end

    def construct_lookup_field_options(options)
      Hash.new.tap do |field_option_hash|
        field_option_hash[:visible_in_portal] = options.fetch(:visible_in_portal, true)
        field_option_hash[:visible_in_public] = options.fetch(:visible_in_public, true)
        field_option_hash[:data_source] = LookupFields::Constants::DATA_SOURCES_BY_TOKEN[options.fetch(:data_source, :all_users)]
        field_option_hash[:bot_question] = options.fetch(:bot_question, '')
        field_option_hash[:link] = options.fetch(:bot_question, '/lookup_choices')
        field_option_hash[:conditions] = options.fetch(:conditions, []).to_json
        field_option_hash[:internal] = options.fetch(:internal, false)
      end
    end

    def construct_visible_initiator_fields
       @eob_params[:visible_initiator_fields] || []
    end

    def construct_item_visibility # By default, true. Can still be overriden in api create
      @eob_params.fetch(:items_visible, true)
    end

    def build_field(options) # here default values are populated as nil. Please check with the formserv end when you are specifying default value other then nil
      {
      label: options.fetch(:label, "#{@eob_params[:name]}"),
      column_name: options.fetch(:column_name, nil), # added default field names
      name: options.fetch(:name, "actor_#{@eob_params[:actor_id]}"),
      placeholder: options.fetch(:placeholder, nil),
      type:  options.fetch(:type, ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_email]),
      default: options.fetch(:default, true),
      required: options.fetch(:required, true),
      position: options.fetch(:position, nil),
      field_options: options.fetch(:field_options, {}),
      field_class: options.fetch(:field_class , "actor_#{INITIATOR}"),
      fields: [],
      action: options.fetch(:action, 'create'),
      id: options.fetch(:id, nil),
      link: options.fetch(:link, nil),
      form_id: service_form.id,
      parent_id: options.fetch(:parent_id, nil)
       }
		end

    def create_actor_fserv
      load_fields_json
      add_section_field
      add_initiator_field if non_initiator?
      bulk_update_fields
    end

    def update_actor_fserv
      rename_field if non_initiator? && name_changed?
      rename_form
      service_form.save
      record_error(service_form)
    end

    def delete_actor_fserv
      load_fields_json
      delete_section_field
      delete_initiator_field
      bulk_update_fields(true)
    end

    def create_actor_fservice
      actors = service_form.form_data[:actors]
      if non_initiator?
        options = @eob_params.dig(:email, :reminder_checked) ? { 'reminder': @eob_params.dig(:email, :interval) } : (load_email_template_by_type.options || {}).except('reminder')
        options = options.with_indifferent_access
        assign_ws_options(options) if esm_enhanced_eob?
        update_email_template(load_email_template_by_type, @eob_params[:email]['subject'], @eob_params[:email]['message'], options)
      end
      service_form.form_data[:actors] = (actors.present? ? actors.push(construct_actor) : [construct_actor])
      service_form.after_commit_callbacks
    end

    def update_actor_fservice
      if non_initiator?
        options = @eob_params.dig(:email, :reminder_checked) ? { 'reminder': @eob_params.dig(:email, :interval) } : (load_email_template_by_actor_id.options || {}).except('reminder')
        options = options.with_indifferent_access
        assign_ws_options(options) if esm_enhanced_eob?
        update_email_template(load_email_template_by_actor_id, @eob_params[:email]['subject'], @eob_params[:email]['message'], options)
      end
      service_form.form_data[:actors].each { |actor| actor.merge!(update_params)  if actor[:id].to_i.eql?(@eob_params[:actor_id].to_i) }
      service_form.after_commit_callbacks(@eob_params[:actor_id])
    end

    def delete_actor_fservice
       destroy_kits
       update_email_template(load_email_template_by_actor_id) if non_initiator?
       service_form.form_data[:actors].each { |actor| actor[:active] = false  if actor[:id].to_i.eql?(@eob_params[:actor_id].to_i) }
       service_form.after_commit_callbacks(@eob_params[:actor_id])
    end

    def available_email_constant
      @email_type ||= service_form.available_email_const
    end

    def load_email_template_by_type
      account.email_notifications.find_by(notification_type: available_email_constant)
		end

    def load_email_template_by_actor_id
       service_form.email_template(@eob_params[:actor_id])
    end

    def update_email_template(email_template, subject = nil, message = nil, options = nil)
      email_template.update(requester_subject_template: subject || default_subject, requester_template: message || default_message, options: options) if email_template
    end

    def default_subject
      I18n.t('js_translations.employee_onboarding.wizard.stakeholder.sample_email_template.subject')
    end

    def default_message
      I18n.t('js_translations.employee_onboarding.wizard.stakeholder.sample_email_template.message')
    end

    def assign_ws_options(options)
      options[:from_email] = @eob_params.dig(:email, :from_email)
      options[:workspace_id] = Account.current.email_configs.find_by(id: @eob_params.dig(:email, :from_email))&.workspace_id
    end

    def esm_enhanced_eob?
      @eob_params.dig(:email, :from_email).present?
    end
  end
end

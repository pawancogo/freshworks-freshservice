# frozen_string_literal: true
module Offboarding
  module ServiceObjects
    class Actor
      include FormService::EmpOnboardingControllerMethods
      include LookupFields::FieldConstructionMethods
      attr_accessor :service_form
      attr_reader :id, :errors, :field, :form

      def self.call(...)
        new(...)
      end

      def initialize(form: Account.current.employee_offboarding_form, params: nil)
        @service_form = form # formserv form
        @id = params[:actor_id].to_i
      end

      def info
        service_form.actors_from_cache.detect { |actor| actor[:id] == id }
      end

      [:name, :internal, :visible_initiator_fields, :software_statuses].each do |elem|
        define_method(elem) do
          info[elem]
        end
      end

      def create(params)
        @eof_params = params
        create_actor_fserv
        return false unless success?
        transaction do
          create_actor_fservice
        end
        success?
      end

      def update(params)
        deleted_field = find_deleted_fields(params)
        @eof_params = params
        @form = load_form
        update_stakeholder_field if @eof_params[:modified_stakeholder_id].present?
        return unless @eof_params[:fields].blank? || (check_lookup_validation && multi_select_limit_validation && no_default_fields_in_dynamic_sections?)
        switch_fields unless non_initiator?
        update_actor_field
        return unless success?
        transaction do
          update_actor_fservice
          service_form.after_commit_callbacks(id)
          SidekiqWorker.enqueue(Offboarding::DeleteFieldsWorker, { deleted_fields: deleted_field }) unless deleted_field.empty?
        end
        success?
      end

      def find_deleted_fields(params)
        actor_id = params[:actor_id]
        fields = params[:fields]
        return [] if fields.nil?
        deleted_fields = []
        extract_deleted_fields(fields, actor_id, deleted_fields)
        deleted_fields
      end

      def extract_deleted_fields(fields, actor_id, deleted_fields)
        fields.each do |field|
          deleted_fields << "#{actor_id}.#{field[:id]}" if field[:deleted]
          extract_deleted_fields(field[:fields], actor_id, deleted_fields) if field[:fields]&.any?
        end
      end

      def delete
        delete_actor_fserv
        return false unless success?
        transaction do
          delete_actor_fservice
        end
      end

      def rename_stakeholder_field(params)
        @field = load_field(params[:name])
        return if @field.blank?
        @field.label = params[:label]
        service_form.save
        record_error(service_form)
        return unless success?
        transaction do
          service_form.after_commit_callbacks(id)
        end
        success?
      end

      private

      def load_form # only the root level fields are available
        service_form.actor_form(id)
      end

      def load_field(name) # here load fields only take fields from initiator form
        service_form.actor_form.active_fields.detect { |field| field if field.name.eql?(name || "actor_#{id}") }
      end

      def load_fields_json
        @form = service_form
        @field = fields_as_json
      end

      def add_section_field
        @field << build_field({type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_section], field_class: 'employee_offboarding_form'})
      end

      def delete_section_field
        @field.delete_if { |f| f['name'].eql?("actor_#{id}") }
      end

      def update_stakeholder_field
        load_fields_json
        (@eof_params[:modified_stakeholder_id] == INITIATOR) ? delete_initiator_field : add_initiator_field
        bulk_update_fields
      end

      def rename_form
        @form ||= load_form
        @form.label = @eof_params[:name] if @form
      end

      def name_changed?
        @form = load_form
        @name_changed ||= @form.label != @eof_params[:name]
      end

      def non_initiator?
        id != INITIATOR && !service_form.is_a?(Offboarding::InitiatorForm)
      end

      def construct_actor
        Hash.new.tap do |actor_hash|
          actor_hash[:id] = id
          actor_hash[:name] = @eof_params[:name]
          actor_hash[:active] = true
          actor_hash[:internal] = @eof_params.fetch(:internal, true)
          actor_hash[:visible_initiator_fields] = construct_visible_initiator_fields || [] if !service_form.is_a?(Offboarding::InitiatorForm)
          if non_initiator?
            actor_hash[:software_statuses] = construct_software_statuses
            actor_hash[:email_type] = available_email_constant
          end
        end
      end

      def update_params
        params = { name: @eof_params[:name] }
        params.merge!({software_statuses: construct_software_statuses}) if service_form.is_a?(Offboarding::SoftwareForm) && !@eof_params[:software_statuses].nil?
        params.merge!({visible_initiator_fields: construct_visible_initiator_fields }) if !@eof_params[:visible_initiator_fields].nil?
        params
      end

      def change_internal_state(name, flag)
        service_form.form_data[:actors].find { |actor| actor[:id].eql?(name.gsub('actor_', '').to_i) }[:internal] = flag.to_bool
        service_form.update_columns(form_data: service_form.form_data)
      end

      def bulk_update_fields
        begin
          service_form.bulk_update_fields({fields: @field})
          record_error(service_form)
      rescue => e
        Rails.logger.info("Employee Offboarding #{service_form.class} bulk update Exception -#{service_form.account_id} #{e.message} \n#{e.backtrace.join("\n\t")}")
        record_new_relic(e)
        end
      end

      def delete_field(name)
        begin
          fserv_field = service_form.find_field_by(:name, name)
          service_form.delete_field(fserv_field.id)
          record_error(service_form)
      rescue => e
        Rails.logger.info("Employee Offboarding #{service_form.class} delete Exception -#{service_form.account_id} #{e.message} \n#{e.backtrace.join("\n\t")}")
        record_new_relic(e)
        end
      end

      def update_actor_field
        update_hash = {}
        begin
          update_hash.merge!(label: @eof_params[:name]) if name_changed?
          update_hash.merge!(fields: @eof_params[:fields]) if @eof_params[:fields].present?
          service_form.update_field @form.id, update_hash if update_hash.present?
          record_error(@form)
      rescue => e
        Rails.logger.info("Employee Offboarding #{service_form.class} save Exception -#{service_form.account_id} #{e.message} \n#{e.backtrace.join("\n\t")}")
        record_new_relic(e)
        end
      end

      def add_initiator_field
        Rails.logger.info "Adding Stakeholder Field - #{@eof_params[:active_actor_id]}"
        options = construct_lookup_field_options({internal: true})
        name = "actor_#{@eof_params[:active_actor_id]}"
        @field.each do |f|  f['fields'] << build_field({type: ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_lookup_bigint], field_options: options,
            parent_id: f['id'], column_name: name, name: name}) if f['name'].eql?("actor_#{INITIATOR}") end
      end

      def delete_initiator_field
        Rails.logger.info "Deleting Stakeholder Field - #{@eof_params[:active_actor_id]}"
        @field.find { |f|  f['name'].eql?('actor_1') }['fields'].delete_if { |f| f['name'].eql?("actor_#{@eof_params[:active_actor_id]}") }
      end

      def rename_initiator_field
        service = account.employee_offboarding_form.actor_service
        service.rename_stakeholder_field({name: "actor_#{id}", label: @eof_params[:name]})
      end

      def record_error(attribute)
        return unless attribute.errors.messages.any?
        @errors = error_message(attribute)
        Rails.logger.info("Employee Offboarding Form save Error - #{@errors}")
      end

      def switch_fields
        new_fields = []
        return if @eof_params[:fields].blank?
        @eof_params[:fields].each_with_object([])do |field, _result_array|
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
          @eof_params[:fields].delete(field)
          new_fields << build_field(field_construct_options).except(:action)
        end
        @eof_params[:fields] += new_fields
      end

      def field_hard_delete(id)
        service_form.delete_field id
        service_form.reload
      end

      def check_lookup_validation
        populate_lookup_error and return false unless validate_lookup_field_creation(@eof_params, @form)
        true
      end

      def multi_select_limit_validation
        populate_lookup_error and return false if get_multi_select_field_count_from_params > MULTISELECT_FIELD_FORM_LIMIT || multi_select_fields.count > MULTISELECT_FIELD_FORM_LIMIT
        true
      end

      # Default fields (e.g. cf_employee_email) must never be placed inside a
      # dynamic-section dropdown (a field with field_options.isSection == true).
      def no_default_fields_in_dynamic_sections?
        return true if nested_section_fields.none? { |field| default_field?(field) }

        populate_save_failure_error
        false
      end

      def nested_section_fields
        Array(@eof_params[:fields]).flat_map do |field|
          dynamic_section?(field) ? Array(field[:fields]) : []
        end
      end

      def dynamic_section?(field)
        field.dig(:field_options, :isSection).to_s == 'true'
      end

      def default_field?(field)
        return false if field[:deleted].to_s == 'true'
        field[:default].to_s == 'true' || field[:custom].to_s == 'false'
      end

      def get_multi_select_field_count_from_params
        @eof_params[:fields].select { |f| [ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_lookup], ServiceFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_multi_select_dropdown]].include?(f[:type]) }&.count
      end

      def multi_select_fields
        load_form.active_fields.select { |field| field if field.multi_select_field? }
      end

      def populate_save_failure_error
        @errors = [I18n.t('js_translations.employee_offboarding.save_failure')]
      end

      def populate_lookup_error
        @errors = [I18n.t('js_translations.employee_onboarding.lookup_validation_failed')]
      end

      def transaction
        begin
          ActiveRecord::Base.transaction do
            yield
          end
      rescue => e # <- assuming all errors need to be logged
        Rails.logger.info("Employee Offboarding Exception #{e}")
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
          if msg =~ /already exists/
            field_name = msg.split(/'/)[-2]
            custom_err = 'name_already_exists'
            error_field_label = construct_error_field_label(field_name)
            I18n.t("js_translations.employee_offboarding.errors.#{custom_err}", field_name: error_field_label)
          elsif msg.to_s.include?('Max custom fields reached'.freeze) # [{:cf_d6=>["Max custom fields reached"]}]
            "#{msg.keys.first.to_s.sub('cf_', '')} - #{msg.values.first.first}"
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
        @eof_params[:visible_initiator_fields] || []
      end

      def construct_software_statuses # By default, true. Can still be overriden in api create
        @eof_params.fetch(:software_statuses, [])
      end

      def build_field(options) # here default values are populated as nil. Please check with the formserv end when you are specifying default value other then nil
        {
            label: options.fetch(:label, "#{@eof_params[:name]}"),
            column_name: options.fetch(:column_name, nil), # added default field names
            name: options.fetch(:name, "actor_#{@eof_params[:actor_id]}"),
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
        bulk_update_fields
      end

      def update_actor_fserv
        return true unless non_initiator? && name_changed?
        rename_form
        service_form.save
        record_error(service_form)
      end

      def delete_actor_fserv
        load_fields_json
        delete_section_field
        bulk_update_fields
      end

      def create_actor_fservice
        actors = service_form.form_data[:actors]
        if @eof_params[:email].present? and non_initiator? and service_form.is_a?(Offboarding::AssetForm)
          options = @eof_params.dig(:email, :reminder_checked) ? { 'reminder': @eof_params.dig(:email, :interval) } : (load_email_template_by_type.options || {}).except('reminder')
          options = options.with_indifferent_access
          assign_ws_options(options) if esm_enhanced_eof?
          update_email_template(load_email_template_by_type, @eof_params[:email]['subject'], @eof_params[:email]['message'], options)
        end
        service_form.form_data[:actors] = (actors.present? ? actors.push(construct_actor) : [construct_actor])
        service_form.after_commit_callbacks
      end

      def update_actor_fservice
        if @eof_params[:email].present? and non_initiator? and service_form.is_a?(Offboarding::AssetForm)
          options = @eof_params.dig(:email, :reminder_checked) ? { 'reminder': @eof_params.dig(:email, :interval) } : (load_email_template_by_actor_id.options || {}).except('reminder')
          options = options.with_indifferent_access
          assign_ws_options(options) if esm_enhanced_eof?
          update_email_template(load_email_template_by_actor_id, @eof_params[:email]['subject'], @eof_params[:email]['message'], options)
          rename_initiator_field if name_changed?
        end
        service_form.form_data[:actors].each { |actor| actor.merge!(update_params)  if actor[:id].to_i.eql?(@eof_params[:actor_id].to_i) }
      end

      def delete_actor_fservice
        update_email_template(load_email_template_by_actor_id) if non_initiator?
        service_form.form_data[:actors].each { |actor| actor[:active] = false  if actor[:id].to_i.eql?(id) }
        service_form.after_commit_callbacks(id)
      end

      def available_email_constant
        @email_type ||= service_form.available_email_const
      end

      def load_email_template_by_type
        account.email_notifications.find_by(notification_type: available_email_constant)
      end

      def load_email_template_by_actor_id
        service_form.email_template(@eof_params.try(:[], :actor_id) || id)
      end

      def update_email_template(email_template, subject = nil, message = nil, options = nil)
        email_template&.update(requester_subject_template: subject || default_subject, requester_template: message || default_message, options: options) if email_template
      end

      def default_subject
        I18n.t('js_translations.employee_offboarding.wizard.stakeholder.sample_email_template.subject').sub!("{cf_employee_name}", "{{cf_employee_name}}")
      end

      def default_message
        I18n.t('js_translations.employee_offboarding.wizard.stakeholder.sample_email_template.message')
      end

      def assign_ws_options(options)
        options[:from_email] = @eof_params.dig(:email, :from_email)
        options[:workspace_id] = Account.current.email_configs.find_by(id: @eof_params.dig(:email, :from_email))&.workspace_id
      end

      def esm_enhanced_eof?
        @eof_params.dig(:email, :from_email).present?
      end

      def success?
        @errors.blank?
      end
    end
  end
end

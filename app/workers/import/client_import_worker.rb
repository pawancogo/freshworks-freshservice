# frozen_string_literal: true
module Import
  class ClientImportWorker < Import::BaseImportWorker
    sidekiq_options queue: :workspace_import

    FIELDS_TO_MAP = {
      email_domain: :email_domains
    }.freeze

    FIELDS_REVERSE_MAP = FIELDS_TO_MAP.invert

    FIELD_ERROR_REMAP = {
      email_domains: 'helpdesk_permissible_domains.domain'.to_sym
    }.freeze

    def initialize_params
      @all_email_domains = Set.new
      Account.current.clients.each do |client|
        add_existing_email_domains(client)
      end
      super
    end

    private

    def add_existing_email_domains(client)
      client.email_domains.each { |domain| @all_email_domains.add(domain.downcase) } if client.email_domains.present?
    end

    def fetch_form_fields
      Account.current.workspace_form_from_cache.active_fields
    end

    def update_or_create_record
      client_params = assign_client_params
      @client.present? ? update_client(client_params) : create_client(client_params)
    end

    def create_client(client_params)
      begin
        ActiveRecord::Base.transaction do
          @client = Client.new
          client_params.each do |k, v|
            @client.send("#{k}=", v)
          end
          validate_using_client_validator(client_params, @client, 'create')
          if !@failed_record && @client.valid?
            @client.save!
            add_existing_email_domains(@client)
            @created_records += 1
          else
            add_errors(client_params)
          end
        end
      rescue => exception
        Rails.logger.error("Error while creating client via import::#{exception.message}\n#{exception.backtrace.join("\n")}") if exception.present?
        add_error(nil, nil, I18n.t('imports.workspace_import.creation_error'))
      end
    end

    def update_client(client_params)
      begin
        ActiveRecord::Base.transaction do
          client_params.each do |k, v|
            @client.send("#{k}=", v)
          end
          validate_using_client_validator(client_params, @client, 'update')
          if !@failed_record && @client.valid?
            @client.save!
            add_existing_email_domains(@client)
            @updated_records += 1
          else
            add_errors(client_params)
          end
        end
      rescue => exception
        Rails.logger.error("Error while updating client via import::#{exception.message}\n#{exception.backtrace.join("\n")}") if exception.present?
        add_error(nil, nil, I18n.t('imports.workspace_import.updation_error'))
      end
    end

    def add_errors(client_params)
      field_names = @form_fields.map(&:name).map(&:to_sym)
      field_names.each do |key|
        internal_key = FIELD_ERROR_REMAP[key]
        mapped_key = FIELDS_REVERSE_MAP[key] || key
        error_messages = @client.errors[internal_key || key]

        add_error(mapped_key, client_params[key], error_messages.join(', ')) if error_messages.present?
      end
    end

    def assign_client_params
      fields = @form_fields.reject { |field| field.type == FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_section] }
      fields.each_with_object({}) do |field, client_params|
        field_name = field.name.to_sym
        processed_value = process_field(field, field_name, @params_hash)
        client_params.merge!(processed_value) if processed_value.present?
      end
    end

    def process_field(field, field_name, params_hash)
      return {} if params_hash[field_name].blank?

      value = determine_field_value(field, field_name, params_hash)
      target_key = FIELDS_TO_MAP[field_name] || field_name
      { target_key => value }
    end

    def determine_field_value(field, field_name, params_hash)
      raw_value = params_hash[field_name]
      case field.type
      when FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_dropdown]
        find_choice_id(field, raw_value)
      when FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_auto_complete]
        string_to_boolean(field.field_options[:multiple]) ? split_and_clean(raw_value) : raw_value
      when FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_decimal]
        raw_value&.to_f
      when FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_number]
        raw_value&.to_i
      when FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[:custom_checkbox]
        string_to_boolean(raw_value)
      else
        raw_value
      end
    end

    private

    def find_choice_id(field, value)
      field.choices.find { |choice| choice.value == value }&.id&.to_i
    end

    def split_and_clean(value)
      value.split(',').map(&:strip).uniq
    end

    def field_validations(params_hash)
      @client = Account.current.clients.find_by(name: params_hash[:name]) if params_hash[:name].present?
      validate_default_clients
      required_fields_validation(params_hash)
      validate_client_status(params_hash[:state]) if params_hash[:state].present?
      validate_email_domain(params_hash[:email_domain]) if params_hash[:email_domain].present?
    end

    def validate_using_client_validator(params_hash, client, action)
      client_params = params_for_validation(params_hash)
      validator = ClientValidation.new(client_params, action, client, false, true)
      return if validator.valid?

      @form_fields.map(&:name).map(&:to_sym).each do |key|
        mapped_key = FIELD_ERROR_REMAP[key] || key
        error_messages = validator.errors[mapped_key]
        add_error(key, client_params[key.to_sym] || client_params[mapped_key.to_sym], error_messages.join(', ')) if error_messages.present?
      end
      add_custom_validation_errors(client_params, validator)
    end

    def add_custom_validation_errors(client_params, validator)
      add_error(:name, client_params[:name], validator.errors[:workspace].join(', ')) if validator.errors[:workspace].present?
      add_error(:p_c_email, client_params[:metadata][:primary_contact], validator.errors[:contact].join(', ')) if validator.errors[:contact].present?
      add_validation_errors_for_location(client_params, validator)
      add_validation_errors_for_email_domains(client_params, validator)
    end

    def add_validation_errors_for_location(client_params, validator)
      %w[name contact_name phone address1 country state city zipcode].each do |key|
        location_key = "metadata.location.#{key}"
        error_messages = validator.errors[location_key]
        add_error("loc_#{key}".to_sym, client_params[:metadata][:location], error_messages.join(', ')) if error_messages.present?
      end
    end

    def add_validation_errors_for_email_domains(client_params, validator)
      return if validator.errors['metadata.email_domains'].blank?

      add_error(:email_domain, client_params[:email_domains], validator.errors['metadata.email_domains'].join(', '))
    end

    def params_for_validation(params_hash)
      {
        name: params_hash[:name],
        state: params_hash[:state],
        description: params_hash[:description],
        email_domains: params_hash[:email_domains],
        metadata: {
          primary_contact: extract_primary_contact_params(params_hash),
          location: extract_location_params(params_hash)
        },
        custom_fields: extract_custom_fields(params_hash)
      }.compact
    end

    def extract_primary_contact_params(params_hash)
      {
        first_name: params_hash[:p_c_first_name],
        last_name: params_hash[:p_c_last_name],
        email: params_hash[:p_c_email],
        phone: params_hash[:p_c_phone]
      }.compact
    end

    def extract_location_params(params_hash)
      {
        name: params_hash[:loc_name],
        contact_name: params_hash[:loc_contact_name],
        phone: params_hash[:loc_phone],
        address1: params_hash[:loc_address],
        country: params_hash[:loc_country],
        state: params_hash[:loc_state],
        city: params_hash[:loc_city],
        zipcode: params_hash[:loc_zipcode]
      }.compact
    end

    def extract_custom_fields(params_hash)
      custom_fields = {}
      params_hash.each do |key, value|
        next unless key.start_with?('cf_')
        custom_fields[key.to_s.gsub('cf_', '').to_sym] = value
      end
      custom_fields
    end

    def validate_client_status(client_status)
      status_code = @form_fields.find { |field| field.name == 'state' }.choices.find { |choice| choice.value == client_status }&.id.to_i || 0
      add_error(:state, client_status, I18n.t('imports.workspace_import.invalid_status_value')) unless status_code > 0
    end

    def validate_default_clients
      return if @client.blank? || @client.display_id.blank?
      add_error(:name, @client.name, I18n.t('cmdb.import.errors.invalid_workspace')) if Client::READ_ONLY_CLIENT_DISPLAY_IDS.include?(@client.display_id.to_i)
    end

    def validate_email_domain(client_email_domains)
      current_domains = @client&.email_domains || []
      client_email_domains.split(',').each do |domain_name|
        domain_name = domain_name.strip.downcase
        next if current_domains.include?(domain_name)

        # validate if domain_name is valid using regex
        add_error(:email_domain, domain_name, I18n.t('imports.workspace_import.invalid_email_domain')) and return unless domain_name.match?(/\A(?!-)[A-Za-z0-9-]{1,63}(?<!-)(\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+\z/)
        add_error(:email_domain, domain_name, I18n.t('imports.workspace_import.domain_error', domain: domain_name)) if @all_email_domains.include?(domain_name)
      end
    end

    def delete_import_record
      Account.current.workspace_import&.destroy
    end
  end
end

# frozen_string_literal: true
module Software::SaasAppProcessor
  extend ActiveSupport::Concern
  # ApplicationConstants are defined with scalar params to be allowed, but the patch in api_initializer.rb handles vector params too.
  # But that's patched only for API layer. So, defining a new constant with additional_data as a Hash.
  DEFAULT_PRIVATE_FIELDS_VECTOR = (Software::ApplicationConstants::DEFAULT_PRIVATE_FIELDS + Software::ApplicationConstants::INTEGRATION_FIELDS - Software::ApplicationConstants::INTEGRATION_EXCLUDED_FIELDS - %w(sources additional_data) + [ {'additional_data' => [{ 'overview' => %w(key value) }, { 'graph_data' => [ 'name', 'description', 'type', { 'data' => [] }, 'metric'] }, 'last_sync_date']} ]).deep_freeze
  DEFAULT_PRIVATE_FIELDS_WITH_2D_DATA_VECTOR = (Software::ApplicationConstants::DEFAULT_PRIVATE_FIELDS + Software::ApplicationConstants::INTEGRATION_FIELDS - Software::ApplicationConstants::INTEGRATION_EXCLUDED_FIELDS - %w(sources additional_data) + [ {'additional_data' => [{ 'overview' => %w(key value) }, { 'graph_data' => [ 'name', 'description', 'type', { 'data' => [ 'name', { 'data' => [] } ] }, 'metric'] }, 'last_sync_date']} ]).deep_freeze

  def create_applications(properties)
    Account.current.system_user_from_cache.make_current
    before_callbacks(properties)
    create_source # to avoid concurrency issues while creating sources in itil_field_choices
    find_or_create(properties)
  end

  private

  def software_scoper
    ::Directory::Software
  end

  def scoper
    Account.current.cmdb_applications
  end

  def before_callbacks(properties)
    set_field_mapping
    validate_params(properties)
    load_name_map
    load_reference_software
    sanitize_params
    load_source
    load_applications
    load_object
    after_load_object
    fix_app_status
    build_object
    set_alias_name
    set_author_type
    set_category_manufacturer
  end

  def find_or_create(properties)
    @item.correlation_id = properties.correlation_id # Setting this to pass along with response through Central Pipeline
    @item.transaction_id = properties.transaction_id
    @item.config_id = properties.config_id
    @item.config_name = properties.config_name || ''
    @item.trace_id = properties.trace_id
    @item.is_hagrid_enabled = properties.is_hagrid_enabled
    action = @item.new_record? ? 'Create' : 'Update'
    # If it is a directory software then change the status of the software as per the priority rules
    fix_saas_app_status(action) if @ref_software.present?

    if @item.save(validate: false)
      properties.success_count += 1
      Rails.logger.info("SaaS Processor: App #{action} Success for {id: #{@item.id}, name: #{@item.name}, acc_id: #{Account.current.id}, correlation_id: #{properties.correlation_id}}")
    else
      error_msg = "SaaS Processor: App #{action} Failed for {id: #{@item.id}, name: #{@item.name}, acc_id: #{Account.current.id}, correlation_id: #{properties.correlation_id}, errors: #{@item.errors.full_messages}}"
      Rails.logger.error(error_msg)
      properties.failure_count += 1
      properties.errors_hash << {error_hash: [{ message: @item.errors.full_messages.to_sentence, code: :unexpected_error, field: nil }], payload: properties.payload}
    end
    properties.application_id = @item.id
    properties.application_name = @item.name
  end

  def fix_saas_app_status(action)
    if Software::ApplicationUserConstants::SOFTWARE_IDP_SOURCES.include?(@payload[:source_list].downcase)
      fix_saas_idp_app_status if action == 'Create'
    else
      fix_saas_direct_app_status
    end
  end

  def fix_saas_idp_app_status
    # While IDP Software Creation/Update
    # - If a direct integration is present for the same software which has state as 'Managed' then create idp software in ignore state
    direct_integration_applications = scoper.joins(:sources).where(directory_ref_id: @ref_software.id).where(application_type: Cmdb::Application::APP_TYPES.key(:saas)).where(status_id: Cmdb::Application::STATUS_KEYS_BY_LABELS[:managed]).where('LOWER(itil_field_choices.value) IN (?)', @item.name.downcase)
    if direct_integration_applications.count > 0
      @item.status_id = Cmdb::Application::STATUS_KEYS_BY_LABELS[:ignored]
      @item.allow_status_change = false
    else
      @item.status_id = Cmdb::Application::STATUS_KEYS_BY_LABELS[:managed]
    end
  end

  def fix_saas_direct_app_status
    # While Direct Integration Software Creation/Update
    # - If software exists with the same name and source is from an IDP and is 'Managed' then move the idp software to ignore state
    idp_applications = scoper.joins(:sources).where(directory_ref_id: @ref_software.id).where(allow_status_change: true).where(application_type: Cmdb::Application::APP_TYPES.key(:saas)).where(status_id: Cmdb::Application::STATUS_KEYS_BY_LABELS[:managed]).where('LOWER(itil_field_choices.value) IN (?)', Software::ApplicationUserConstants::SOFTWARE_IDP_SOURCES);
    idp_applications.each do |idp_application|
      idp_application.status_id = Cmdb::Application::STATUS_KEYS_BY_LABELS[:ignored]
      idp_application.allow_status_change = false
      idp_application.save(validate: false)
    end
  end

  def create_source
    Cmdb::ApplicationSource.create(value: @payload[:source_list]) unless Cmdb::ApplicationSource.where(value: @payload[:source_list].downcase).exists?
  end

  def set_field_mapping
    @api_field_mapping = Software::ApplicationConstants::API_FIELD_MAPPING.dup
  end

  def validate_params(properties)
    @payload =  ActionController::Parameters.new(properties.payload).permit(Software::ApplicationConstants::APP_WITH_NESTED_GRAPH_FILEDS.include?(properties.payload[:source].downcase) ? DEFAULT_PRIVATE_FIELDS_WITH_2D_DATA_VECTOR : DEFAULT_PRIVATE_FIELDS_VECTOR)
    ParamsHelper.assign_and_clean_params(@api_field_mapping.invert, @payload)
    @app_filter = Software::ApplicationFilterValidation.new(@payload)
    @app_filter.instance_variable_set('@action', 'find_or_create')
    build_custom_errors(@app_filter, true) unless @app_filter.valid?
    validate_usage_fields unless @app_filter.errors[:additional_data].present?
    return unless @errors.present? # log and exit if validation errors exist
    error_resp = @errors.each_with_object([]) do |error, result|
      h = { field: error.field, message: error.message, code: error.code }
      # h.merge!(nested_field: "#{error.field}.#{error.nested_field}") if error.nested_field # Commented since this NA case, but having it intact with bad_request_error.json.api
      result << h
    end
    raise Software::Error::SaasProcessorError.new("#{ErrorConstants::ERROR_MESSAGES[:validation_failure]} : #{error_resp.inspect}")
  end

  def validate_usage_fields
    return unless @payload['additional_data']
    validate_overview unless @app_filter.errors[:overview].present?
    validate_graph_data unless @app_filter.errors[:graph_data].present?
  end

  def validate_overview
    return unless (overview = @payload['additional_data']['overview'])
    overview.each do |line_item|
      usage_validation = Software::ApplicationUsageValidation.new(line_item, :overview)
      frame_errors(usage_validation, :overview, line_item) if usage_validation.errors.present? || !usage_validation.valid?
    end
  end

  def validate_graph_data
    return unless (graph_data = @payload['additional_data']['graph_data'])
    graph_data.each do |line_item|
      usage_validation = Software::ApplicationUsageValidation.new(line_item, :graph_data)
      usage_validation.instance_variable_set('@nested_data', true) if Software::ApplicationConstants::APP_WITH_NESTED_GRAPH_FILEDS.include?(@payload['source'].downcase)
      usage_validation.usage = 'graph'
      frame_errors(usage_validation, :graph_data, line_item) if usage_validation.errors.present? || !usage_validation.valid?
    end
  end

  def load_name_map
    @software_id_vs_names = software_scoper.get_name_map
  end

  def load_reference_software
    # name to be renamed to product_name
    product_name = @payload[:name].strip.downcase
    # label to be renamed to name
    application_name = @payload[:label].strip.downcase
    ref_software_id = @software_id_vs_names[product_name] || @software_id_vs_names[application_name]
    @ref_software = software_scoper.find(ref_software_id) if ref_software_id.present?
  end

  def sanitize_params
    @payload[:application_type] = Cmdb::Application::APP_TYPES.key(@payload[:application_type].to_sym)
    @payload[:category_name] = (@payload.delete(:category) || '') if @payload.key? :category # if category is null, marking it "" to nullify it.
    @payload[:source_list] = RailsFullSanitizer.sanitize(@payload.delete(:source))
    @payload[:instance_identifier] = RailsFullSanitizer.sanitize(@payload[:instance_identifier]) if @payload[:instance_identifier].present?
    sanitize_additional_data
  end

  def sanitize_additional_data
    return if (additional_data = @payload.delete(:additional_data)).blank?
    Software::ApplicationConstants::USAGE_FIELDS.each do |field|
      if field.eql? 'last_sync_date'
        @payload[field] = additional_data[field] ? Time.parse(additional_data[field]).utc : nil
      else
        @payload[field] = additional_data[field] || []
      end
    end
  end

  def load_source
    @source = Cmdb::ApplicationSource.find_by(value: @payload[:source_list])
  end

  def possible_records
    Sharding.run_on_slave do
      @possible_records ||= {}.tap do |h|
        @items.each do |item|
          h[:with_inst_id_and_source] ||= item if inst_id_and_source_match?(item)
          h[:source_with_config_id_or_label] ||= item if source_with_config_id_or_label_match?(item)
          h[:with_name_and_source] ||= item if only_name_and_source_match?(item)
          h[:with_name] ||= item if only_name_match?(item)
        end
      end
    end
  end

  def load_object
    @item = possible_records[:with_inst_id_and_source] || possible_records[:source_with_config_id_or_label] || possible_records[:with_name_and_source] || possible_records[:with_name]
  end

  def inst_id_and_source_match?(item)
    @payload[:instance_identifier].present? && item.instance_identifier.eql?(@payload[:instance_identifier]) && item.sources.include?(@source)
  end

  def source_with_config_id_or_label_match?(item)
    # instance_identifier may not be there, if the integration is dropped and configured again. In this case just match config_id or label and source to get matching application record.
    @payload[:instance_identifier].nil? && (item&.config_id&.eql?(@payload[:config_id]) || item&.alias_name&.casecmp?(@payload[:label])) && item.sources.include?(@source)
  end

  def only_name_and_source_match?(item)
    item&.alias_name&.casecmp?(@payload[:label]) && item.sources.include?(@source) && item.instance_identifier.blank? && item.config_id.blank?
  end

  def only_name_match?(item)
    item&.alias_name&.casecmp?(@payload[:label]) && item.sources.empty? && item.instance_identifier.blank? && item.config_id.blank?
  end

  def joins
    return unless @source.present?
    "LEFT JOIN cmdb_source_mappings ON cmdb_source_mappings.account_id = cmdb_applications.account_id AND cmdb_source_mappings.item_id = cmdb_applications.id AND cmdb_source_mappings.item_type = #{Cmdb::SourceMapping::ITEM_TYPES[:application]}
     LEFT JOIN itil_field_choices ON itil_field_choices.account_id = cmdb_source_mappings.account_id AND itil_field_choices.choice_id = cmdb_source_mappings.source_id AND itil_field_choices.field_type = #{Itil::FieldChoice::FIELD_TYPE[:cmdb_application_source]}"
  end

  def conditions
    cond = String.new('cmdb_applications.author_type != ? AND (cmdb_applications.alias_name = ?')
    cond_params = [Cmdb::Application::AUTHOR_TYPE[:asset_discovery], @payload[:label]]
    if @ref_software.present?
      cond += ' OR cmdb_applications.directory_ref_id = ?'
      cond_params << @ref_software.id
    end
    return [ cond + ')' ].concat(cond_params) unless @source.present? && @payload[:instance_identifier].present?
    cond += ' OR (itil_field_choices.value = ? AND cmdb_applications.instance_identifier = ?))'
    cond_params += [@payload[:source_list], @payload[:instance_identifier]]
    [ cond ].concat(cond_params)
  end

  def load_applications
    Sharding.run_on_slave do
      @items = scoper.joins(joins).includes([:sources, :application_category, :manufacturer, :manager]).where(conditions).order(:id)
    end
  end

  def after_load_object
    enrich_with_reference if @ref_software
    @payload[:saas_discovered] = true
  end

  def enrich_with_reference
    @payload[:directory_ref_id] = @ref_software.id
    @payload[:description] = @ref_software.description if @payload[:description].nil? && @item&.description.nil?
    @payload[:category_name] = @ref_software.category&.first if @payload[:category_name].nil? && @item&.category_id.nil?
    @payload[:manufacturer_name] = @ref_software.publisher_name if @item&.manufacturer_id.nil?
  end

  def fix_app_status
    if @payload.key? :status
      @payload[:status_id] = Cmdb::Application::STATUS_KEYS_BY_LABELS[(@payload.delete(:status).try(:split) || []).join('_').to_sym]
    else
      @payload[:status_id] = Cmdb::Application::STATUS_KEYS_BY_LABELS[:discovered] if @item.nil? || @item.status_id.blank?
    end
  end

  def build_object
    return unless @item.nil?
    @item = scoper.new(@payload.except(:label))
    @item.workspace_id = Workspace.primary_workspace.display_id
    @item
  end

  def set_category_manufacturer
    @item.attributes = @payload unless @item.new_record?
    @item.set_category
    @item.set_manufacturer
  end

  def set_alias_name
    @payload.delete(:name)
    label = @payload.delete(:label)
    if @item.new_record?
      @item.alias_name = @item.name = label
    else
      @payload[:name] = label if @item.name.eql?(@item.alias_name)
      @item.alias_name = label
    end
  end

  def set_author_type
    @item.author_type = Cmdb::Application::AUTHOR_TYPE[@payload[:source_list]&.downcase&.to_sym] || 0
  end

  # Error Processing Related methods - START
  def frame_errors(item, type, data)
    build_errors("#{type}": { message: get_error_message_list(item).join('; ') + " (#{data.to_s.gsub('"', '\'')})" })
  end

  def get_error_message_list(item)
    err_list = ErrorHelper.format_error(item.errors, build_options(item, true))
    err_message = []
    err_list.each do |err|
      err_message << "#{err.field}: #{err.message}"
    end
    err_message
  end

  def set_custom_errors(item = @item)
    ErrorHelper.rename_error_fields(@api_field_mapping, item)
  end

  def error_options_mappings
    @api_field_mapping
  end
  # Error Processing Related methods - END
end

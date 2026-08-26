# frozen_string_literal: true
class Software::SoftwareExporter < Export::Exporter
  include FormatDates
  include DateTimeFormatter
  include MspContentChange

  FILE_NAME_MAPPING = {
    application: 'software',
    asset_installation: '%{asset_name}_software',
    application_installation: '%{application_name}_installation',
    application_user: '%{application_name}_users'
  }

  EXPORT_TYPE_TO_OPTIONS_SERVICE_CLASS = {
    'application' => 'Software::SoftwareDataExport::SoftwareExportOptionsService',
    'application_user' => 'Software::SoftwareDataExport::SoftwareUserExportOptionsService',
    'asset_installation' => 'Software::SoftwareDataExport::AssetInstallationExportOptionsService',
    'application_installation' => 'Software::SoftwareDataExport::SoftwareInstallationExportOptionsService'
  }

  def initialize_params
    init_current_account
    set_current_user
    super
    @export_columns = Software::ExportColumnsProvider.call({account: Account.current, user: User.current, export_params: export_params})
    @app_user_usage_fields = []
    @custom_fields_info = []
  end

  def form_headers
    @fields = @export_columns[:default_fields]
    @app_user_usage_fields = @fields.map { |field| field[:value] if field[:user_additional_field] }.compact if @export_type.eql? 'application_user'
    @custom_fields_info = @export_columns[:custom_fields] if @export_type.eql? 'application'
    get_headers(@fields)
  end

  def export_data(records = [])
    @no_export_data = true
    @records = records
    batch_process
    @records
  end

  def batch_process
    send("get_#{@export_type.pluralize}").find_in_batches(batch_size: 500) do |batch|
      @no_export_data = false
      if @export_type.eql? 'application'
        app_ids = batch.map(&:id)
      end
      batch.each do |item|
        @records << send("get_#{@export_type}_record", item)
      end
    end
  end

  def get_data(item, key)
    item.send(key)
  end

  def get_usage_data(item, key)
    data = item.fixed_usage_columns_data[key]
    data = data.join(',') if data.is_a?(Array)
    data
  end

  def application_scoper
    @current_account.cmdb_applications.permissible(@current_user)
  end

  def get_applications
    filter_hash = ( (export_params[:filter].present? && export_params[:filter] != 'all') ? JSON.parse(export_params[:filter]) : [] )
    ws_filter = filter_hash.select { |filter| filter['condition'] == 'workspace_id' }
    if ws_filter.blank?
      privileged_ws_ids = Cmdb::ExportCiRoleValidation.new.privileged_ws_ids
      filter_hash << { "condition" => "workspace_id", "operator" => "is_in", "value" => privileged_ws_ids.join(',') }
      export_params[:filter] = filter_hash.to_json
    end

    filter_params = {
      filter: export_params[:filter],
      includes: [:manufacturer, :application_category, :manager, :sources, :flexifield_0, :flexifield_1],
      from_export: true
    }
    application_scoper.filter_records(params: filter_params, filter: 'Cmdb::Filters::ApplicationFilter' )
  end

  def get_application_installations
    application = application_scoper.find_by(id: export_params[:application_id])
    return Cmdb::ApplicationInstallation.none unless application
    @file_name_options = { application_name: application.name }
    privileged_ws_ids = Cmdb::ExportCiRoleValidation.new.privileged_ws_ids
    application.application_installations.joins(:config_item).where(config_item: { workspace_id: privileged_ws_ids}).includes(config_item: [:user, :department])
  end

  def get_application_users
    application = application_scoper.find_by(id: export_params[:application_id])
    return Cmdb::ApplicationUser.none unless application
    @file_name_options = { application_name: application.name }
    application.application_users.joins(:user).includes(:license, :sources, user: [:departments])
  end

  def get_asset_installations
    asset = @current_account.config_items.permissible(@current_user).find_by(display_id: export_params[:asset_id])
    return Cmdb::ApplicationInstallation.none unless asset
    @file_name_options = { asset_name: asset.name }
    privileged_ws_ids = Cmdb::ExportCiRoleValidation.new.privileged_ws_ids
    asset.application_installations.joins(:application).where(application: { workspace_id: privileged_ws_ids }).includes(:application)
  end

  def get_application_record(item)
    record = []
    @fields.each do |field|
      if field[:value].eql? 'source_names'
        record << get_data(item, field[:value]).join(',')
      elsif %w(created_at updated_at).include?(field[:value])
        record << formated_date(get_data(item, field[:value]), {format: :short_day_separated, include_year: true})
      else
        record << escape_html(strip_formula_injection(get_data(item, field[:value])))
      end
    end
    custom_fields_data = get_application_custom_fields_data(item)
    @custom_fields_info.each do |custom_field|
      column_name = custom_field[:value]
      if custom_field[:type].eql?(Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_date])
        record << formated_date(custom_fields_data[column_name], {format: :short_day_separated, include_year: true})
      else
        app_field_value = custom_fields_data[column_name]
        app_field_value = custom_field[:choices][app_field_value.to_s] if custom_field[:type].eql?(Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown]) # app_field_value will contain id if type is of drop-down, so mapping id to value.
        record << escape_html(strip_formula_injection(app_field_value))
      end
    end
    record
  end

  def get_application_custom_fields_data(app)
    app.custom_field
  end

  def get_application_installation_record(item)
    record = []
    @fields.each do |field|
      if field[:value].eql? 'installed_date'
        date_value = get_data(item, field[:value])
        record << (date_value ? formated_date(date_value.utc, { format: :short_day_separated, include_year: true }) : nil)
      else
        record << escape_html(strip_formula_injection(get_data(item, field[:value])))
      end
    end
    record
  end

  def get_application_user_record(item)
    record = []
    @fields.each do |field|
      if %w(first_used last_used allocated_date).include?(field[:value])
        date_value = get_data(item, field[:value])
        record << (date_value ? formated_date(date_value, { format: :short_day_separated, include_year: true }) : nil)
      elsif @app_user_usage_fields.include?(field[:value])
        record << get_usage_data(item, field[:value])
      elsif %w(source_names license_type device_activations).include?(field[:value])
        record << get_data(item, field[:value])&.join(',')
      else
        record << escape_html(strip_formula_injection(get_data(item, field[:value])))
      end
    end
    record
  end

  def get_asset_installation_record(item)
    record = []
    @fields.each do |field|
      if field[:value].eql? 'installed_date'
        date_value = get_data(item, field[:value])
        record << (date_value ? formated_date(date_value.utc, { format: :short_day_separated, include_year: true }) : nil)
      else
        record << escape_html(strip_formula_injection(get_data(item, field[:value])))
      end
    end
    record
  end

  def get_headers(fields)
    labels = []
    fields.each do |header|
      labels << "#{header[:label]}"
    end
    @custom_fields_info.each do |header1|
      labels << header1[:label]
    end
    labels
  end

  def file_name
    export_prefix = FILE_NAME_MAPPING[@export_type.to_sym] % (@file_name_options || {})
    "#{export_prefix}_export_#{@current_account.id}_#{@current_user.id}.#{export_params[:format]}"
  end

  private

  def check_and_create_export
    limit_data_exports
    @item = @current_account.data_exports.new(source: DataExport::EXPORT_TYPE[@export_type.to_sym],  user_id: @current_user.try(:id), status: DataExport::EXPORT_STATUS[:started])
    options = export_options(@export_type)
    client_ip = options.delete(:client_ip)
    @item.options = options
    @item.client_ip = client_ip
    @item.save
  end

  def export_options(export_type)
    @export_params[:export_columns] = @export_columns
    EXPORT_TYPE_TO_OPTIONS_SERVICE_CLASS[export_type].constantize.build_options(@export_params)
  end
end

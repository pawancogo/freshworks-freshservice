# frozen_string_literal: true
class Cmdb::SoftwareUsageService
  include Cmdb::SoftwareHelperMethods

  CMDB_APP_INS_COLUMNS = [:id, :application_id, :config_item_id, :first_used, :last_used, :usage_data]
  FIELDS_TO_BE_PASSED_TO_CENTRAL = [:first_used, :last_used] # add usage_data when needed.

  def initialize(current_account, config_item, data_hash)
    @account = current_account
    @installed_machine = config_item if config_item
    @data_hash = data_hash.with_indifferent_access
    @softwares = @data_hash['software_usage'] || []
    # Hash of {"name" => "sanitized_name"}
    @discovered_app_names = @softwares.map do |sw|
      [sw[:Name].downcase, Cmdb::Application.trim(RailsFullSanitizer.sanitize((sw[:Name] || '').strip), Cmdb::Application.columns_hash['name'].limit)]
    end.to_h
  end

  def add_software_usage_data
    begin
      return if @softwares.blank?
      current_installations_by_name = {}
      # Fetch the existing app_installations and its applications.
      OpenTelemetry.tracer_provider.tracer.in_span("Custom/SoftwareUsageService/add_software_usage_data/fetch_existing_installations") do
        current_installations_by_name, _existing_app_ids = current_installations(@installed_machine)
      end
      bulk_update_values = process_data(current_installations_by_name)
      track_record_changes(bulk_update_values)
      bulk_insert(Cmdb::ApplicationInstallation, CMDB_APP_INS_COLUMNS, bulk_update_values)
      bulk_updated_app_install_ids = @record_changes.keys
      @account.cmdb_application_installations.where('id in (?)', bulk_updated_app_install_ids).find_each(batch_size: 500).each do |app_installation|
        app_installation.raw_sql_action = 'update'
        params = app_installation.collect_properties_v2({model_changes: @record_changes[app_installation.id]})
        app_installation.push_to_central_v2(params)
      end
    rescue => e
      Rails.logger.error "Error in adding software usage data for account: #{@account.id} - #{e}, #{e.backtrace.join("\n")}"
      NewRelic::Agent.notice_error(e, {account_id: @account.id})
    end
  end

  def track_record_changes(bulk_update_values)
    @record_changes = {}
    bulk_update_values_hash = {}
    bulk_update_values.each do |value|
      # { 65 => { :id => 65, :application_id => 132, :config_item_id => 2286, :first_used => Sat, 16 Oct 2021, :last_used => Sat, 16 Oct 2021, :usage_data => 70368744177664 }, 56 => .. }
      bulk_update_values_hash[value[0]] = CMDB_APP_INS_COLUMNS.zip(value).to_h
    end
    bulk_update_app_install_ids = bulk_update_values_hash.keys
    @account.cmdb_application_installations.where(id: bulk_update_app_install_ids).find_each(batch_size: 500).each do |app_installation|
      FIELDS_TO_BE_PASSED_TO_CENTRAL.each do | column |
        app_installation.send(:"#{column}=", bulk_update_values_hash[app_installation.id][column])
      end
      next if app_installation.changes.empty?
      @record_changes[app_installation.id] = (app_installation.changes).merge('updated_at' => [app_installation.updated_at, nil]) # nil will be replaced by bulk updation updated time in the model.
    end
  end

  def process_data(current_installations_by_name)
    bulk_update_values = []
    @softwares.each do |software|
      begin
        sw_name = @discovered_app_names[software[:Name].downcase]
        next if sw_name.blank?
        downcased_sw_name = sw_name.downcase
        if current_installations_by_name[downcased_sw_name].present?
          next unless current_installations_by_name[downcased_sw_name].application.update_installations_usage
          value = assign_values(software, current_installations_by_name[downcased_sw_name])
          bulk_update_values << value if value.present?
        end
      rescue => e
        Rails.logger.error "Error during softwre udpate : { account_id: #{@account.id}, software_name: #{sw_name}, installed_machine_id: #{@installed_machine.id}, error: #{e.message}"
      end
    end
    bulk_update_values
  end

  def assign_values(software, current_inst)
    software[:UsageData] = get_usage_data(software[:LastUsedDates], current_inst.usage_data, {item_name: 'software', item_id: software[:Name], account_id: @account.id})
    return [] if software[:UsageData].to_i == current_inst.usage_data.to_i
    software[:LastUsedDates] = get_valid_dates(software[:LastUsedDates])
    software[:FirstUsed] = get_first_used(software[:LastUsedDates], current_inst.first_used)
    software[:LastUsed] = get_last_used(software[:LastUsedDates], current_inst.last_used)
    sanitize_data(software, current_inst)
  end

  def sanitize_data(software, current_inst)
    sanitized_software = sanitize_software_fields(software)
    [current_inst.id, current_inst.application_id, current_inst.config_item_id, sanitized_software[:FirstUsed], sanitized_software[:LastUsed], sanitized_software[:UsageData]]
  end

  def bulk_insert(klass, columns, values, validation = true, batch_size = 500)
    klass.import columns, values, validate: validation, batch_size: batch_size, on_duplicate_key_update: [:first_used, :last_used, :usage_data]
  end

  def get_first_used(login_dates_array, previous_first_used_date)
    previous_first_used_date = previous_first_used_date.to_datetime.utc unless previous_first_used_date.blank?
    [ login_dates_array.min, previous_first_used_date ].compact.min
  end

  def get_last_used(login_dates_array, previous_last_used_date)
    previous_last_used_date = previous_last_used_date.to_datetime.utc unless previous_last_used_date.blank?
    [ login_dates_array.max, previous_last_used_date ].compact.max
  end

  def get_valid_dates(last_used_dates)
    valid_dates = []
    last_used_dates.each do |date|
      valid_dates << DateTime.strptime(date, Software::ApplicationUserConstants::SOFTWARE_USAGE_DATE_FORMAT) if date_valid?(date)
    end
    valid_dates
  end
end

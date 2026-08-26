# frozen_string_literal: true
module Cmdb::Discovery
  class InstalledApplicationsUpsert < ApplicationService
    include Cmdb::SoftwareHelperMethods
    include Cmdb::ApplicationInstallationDestroyHelper

    APP_INSTALLATION_COLUMNS = [:application_id, :config_item_id, :application_version, :installed_date, :installation_path, :source]
    APP_CATEGORY_COLUMNS = [:name]
    VENDOR_COLUMNS = [:name, :vendor_type, :api_name]
    CMDB_APP_COLUMNS = [:name, :status_id, :manufacturer_id, :category_id, :author_type]

    attr_reader :installed_machine, :softwares, :discovered_app_names

    def initialize(config_item, data_hash, order_apps = false)
      @installed_machine = config_item
      # agent scan and probe scan save the software data differently and to keep that same, we are changing hash
      @data_hash = data_hash.is_a?(HashWithIndifferentAccess) ? data_hash : data_hash.with_indifferent_access
      @softwares = @data_hash['Softwares']['applications'] || []
      @softwares = @softwares.sort_by { |software| [software[:softwareLocation], software[:softwareVersion]] }.uniq { |software| software[:softwareName]&.strip } if order_apps # Sort by will fail if software location or software version is nil for any software, so make sure they are not nil
      @discovered_app_names = @softwares.map do |sw|
        [sw[:softwareName].downcase, Cmdb::Application.trim(RailsFullSanitizer.sanitize((sw[:softwareName] || '').strip), Cmdb::Application.columns_hash['name'].limit)]
      end.to_h # Hash of {"name" => "sanitized_name"}
    end

    def call
      begin
        process_installations if softwares.present?
        return { success: true }
      rescue => e
        return { success: false, error: e.message }
      end
    end

    private

    # INSTALLATIONS PROCESSING - START
    def process_installations
      # TODO - MSK : Implement way of differenciating application's installed machine's list for trashed hardware assets.
      begin
        current_installations_by_name = {}
        existing_app_ids = []
        OpenTelemetry.tracer_provider.tracer.in_span('Custom/InstalledApplicationsUpsert/process_installations/fetch_existing_installations') do
          # Fetch the existing app_installations and its applications.
          current_installations_by_name, existing_app_ids = current_installations(installed_machine)
        end
        installed_applications = process_applications # installed_applications format: {"sw_name" => {"id" => 1, "name" => "sw_name",...}...}
        upsert_installations(installed_applications, current_installations_by_name)
        uninstall_applications(existing_app_ids - installed_applications.map { |_app_name, app| app['id'] })
      rescue => e
        NewRelic::Agent.notice_error(e, {account_id: current_account.id})
        raise e
      end
    end

    # rubocop:disable Metrics/AbcSize
    def upsert_installations(installed_applications, current_installations_by_name)
      new_app_ids, new_installation_values = [], []
      OpenTelemetry.tracer_provider.tracer.in_span('Custom/InstalledApplicationsUpsert/upsert_installations') do
        softwares.each do |software|
          begin
            downcased_sw_name = discovered_app_names[software[:softwareName].downcase]&.downcase
            if current_installations_by_name[downcased_sw_name].present?
              update_installation(current_installations_by_name[downcased_sw_name], software)
            elsif !downcased_sw_name.blank?
              # new installation
              new_app_ids << installed_applications[downcased_sw_name]['id']
              sanitized_software = sanitize_software_fields(software)
              new_installation_values << [installed_applications[downcased_sw_name]['id'], installed_machine.id, sanitized_software[:softwareVersion], sanitized_software[:softwareInstallDate], sanitized_software[:softwareLocation], Cmdb::ApplicationInstallation::SOURCE[:discovery]]
            end
          rescue => e
            Rails.logger.error "ApplicationInstallationError in upsert_installations: { account_id: #{current_account.id}, software_name: #{downcased_sw_name}, installed_machine_id: #{installed_machine.id}, error: #{e.message}"
          end
        end
      end
      bulk_insert(Cmdb::ApplicationInstallation, APP_INSTALLATION_COLUMNS, new_installation_values)
      application_installation_callbacks(@installed_machine.id, new_app_ids)
      mark_applications_for_resync(new_app_ids)
    end

    def update_installation(app_ins, software)
      sanitized_software = sanitize_software_fields(software)
      app_ins.assign_attributes({ application_version: sanitized_software[:softwareVersion], installed_date: sanitized_software[:softwareInstallDate], installation_path: sanitized_software[:softwareLocation], source: Cmdb::ApplicationInstallation::SOURCE[:discovery] })
      app_ins.save if app_ins.changes.present?
    end
    # INSTALLATIONS PROCESSING - END

    # APPLICATIONS PROCESSING - START
    def process_applications
      current_apps = get_records(klass: Cmdb::Application, column_name: :name, column_values: discovered_app_names.values, select_cols: [:id, :name] ).transform_keys(&:downcase)
      new_app_list, new_app_names, publishers, categories = new_applications(current_apps)
      return current_apps if !new_app_list.present?
      # return both new and existing application IDs
      publishers_list = add_vendors(publishers)
      categories_list = add_categories(categories)
      add_applications(new_app_list, publishers_list, categories_list)
      current_apps.merge(get_records(klass: Cmdb::Application, column_name: :name, column_values: new_app_names, select_cols: [:id, :name] ).transform_keys(&:downcase))
    end

    def uninstall_applications(uninstalled_app_ids)
      # Remove the existing installations if discovery didn't bring those (Assuming that the softwares were uninstalled)
      return if !uninstalled_app_ids.present?
      conditions = ActiveRecord::Base.send(:sanitize_sql_array, ['application_id in (?) AND config_item_id = ?', uninstalled_app_ids, @installed_machine.id])
      bulk_delete_installations(conditions)
      mark_applications_for_resync(uninstalled_app_ids)
    end

    def new_applications(current_apps)
      new_app_list, new_app_names, publishers, categories = [], [], [], []
      OpenTelemetry.tracer_provider.tracer.in_span('Custom/InstalledApplicationsUpsert/new_applications') do
        # Preparing 'publishers', 'categories' for bulk insert only if it is a newly discovered software
        softwares.each do |sw_app|
          sw_name = discovered_app_names[sw_app[:softwareName].downcase]
          next if sw_name.blank? || current_apps[sw_name.downcase].present?
          # new application
          app = app_hash(sw_name, sw_app)
          new_app_names << sw_name
          publishers << app[:publisher]
          categories << app[:category]
          new_app_list << app
        end
      end
      publishers.compact!
      publishers.uniq!
      categories.compact!
      categories.uniq!
      return new_app_list, new_app_names, publishers, categories
    end

    def app_hash(sw_name, sw_app)
      app_classification = software_info(sw_name)
      publisher = (sw_app[:softwarePublisher].present? ? RailsFullSanitizer.sanitize((sw_app[:softwarePublisher] || '').strip) : app_classification['publisher'])
      publisher = nil if publisher.blank? || publisher.eql?('-')
      {
        name: sw_name,
        type: sw_app[:softwareType].present? ? sw_app[:softwareType].strip : app_classification['type'],
        publisher: publisher,
        category: app_classification['category']
      }
    end

    def add_vendors(publishers)
      sanitized_publishers = publishers.map { |publisher| sanitize_text_field(publisher) }
      current_publishers = get_records(klass: Itil::Vendor, column_name: :name, column_values: sanitized_publishers, select_cols: [:id, :name])
      new_publishers = sanitized_publishers - current_publishers.keys
      return current_publishers if new_publishers.empty?
      bulk_insert(Itil::Vendor, VENDOR_COLUMNS, new_publishers.map { |pname| [pname, 1, Itil::Vendor.api_name_formator(pname)] }, false)
      vendor_callbacks(new_publishers)
      current_publishers.merge(get_records(klass: Itil::Vendor, column_name: :name, column_values: new_publishers, select_cols: [:id, :name]))
    end

    def sanitize_text_field(value)
      RailsFullSanitizer.sanitize(Helpdesk::HtmlSanitizer.clean(value).try(:gsub, '&amp;', '&'))
    end

    def add_categories(categories)
      current_categories = get_records(klass: Cmdb::ApplicationCategory, column_name: :name, column_values: categories, select_cols: [:id, :name])
      new_categories = categories - current_categories.keys
      return current_categories if new_categories.empty?
      bulk_insert(Cmdb::ApplicationCategory, APP_CATEGORY_COLUMNS, new_categories)
      current_categories.merge(get_records(klass: Cmdb::ApplicationCategory, column_name: :name, column_values: categories, select_cols: [:id, :name]))
    end

    def add_applications(new_app_list, publishers_list, categories_list)
      new_app_list.each do |app|
        next if Cmdb::Application.find_by(name: app[:name], author_type: Cmdb::Application::AUTHOR_TYPE[:asset_discovery])
        begin
          app_record = { name: app[:name], status_id: Cmdb::Application::STATUS_CODES.key(app[:type].try(:to_sym)) || Cmdb::Application::STATUS_CODES.key(:discovered), manufacturer_id: publishers_list[app[:publisher]].try(:[], 'id'), category_id: categories_list[app[:category]].try(:[], 'id'), author_type: Cmdb::Application::AUTHOR_TYPE[:asset_discovery] }
          new_app = Cmdb::Application.new(ActionController::Parameters.new(app_record).permit(CMDB_APP_COLUMNS))
          new_app.workspace_id = Workspace.primary_workspace.display_id
          new_app.save!(validate: false)
        rescue ActiveRecord::RecordNotUnique
          Rails.logger.error "AddApplicationError in InstalledApplicationsUpsert: { account_id: #{current_account.id}, software_name: #{app[:name]} }"
        rescue => e
          NewRelic::Agent.notice_error(e, {account_id: current_account.id, name: app[:name], message: "Asset discovery error while adding applications - #{e.message}"})
        end
      end
    end

    def application_installation_callbacks(installed_machine_id, new_app_ids)
      current_account.cmdb_application_installations.where('config_item_id = ? AND application_id in (?)', installed_machine_id, new_app_ids).find_each(batch_size: 500).each do |app_installation|
        app_installation.raw_sql_action = 'create'
        app_installation.set_actor
        app_installation.push_to_central_v2
      end
    end

    def vendor_callbacks(new_publishers)
      OpenTelemetry.tracer_provider.tracer.in_span('Custom/InstalledApplicationsUpsert/vendor_callbacks') do
        get_records(klass: Itil::Vendor, column_name: :name, column_values: new_publishers, return_active_record: true).each do |_vendor_name, vendor|
          vendor.generate_event_id
          vendor.send_to_esv2
          vendor.from_discovery = true
          vendor.push_to_central_v2
          vendor.populate_configuration # Todo: Generic handling for bulk scenarios
        end
      end
    end

    def mark_applications_for_resync(app_ids)
      return if app_ids.blank?
      ActiveRecord::Base.execute('update cmdb_applications SET is_synced_to_central = 0 where account_id = ? AND id in (?)', current_account.id, app_ids)
      BaseRedis.sadd(Itil::RedisKeys::CMDB_APP_SYNC_ACCOUNTS, current_account.id)
    end
    # APPLICATIONS PROCESSING - END

    def bulk_insert(klass, columns, values, validation = true, batch_size = 500)
      # should not be used when you need the callbacks
      klass.import columns, values, validate: validation, batch_size: batch_size, on_duplicate_key_ignore: true if columns.present? && values.present?
    end

    def get_records(klass:, column_name:, column_values:, select_cols: [], batch_size: 500, return_active_record: false)
      select_condition = "#{column_name} in (?)"
      select_condition += " AND author_type = #{Cmdb::Application::AUTHOR_TYPE[:asset_discovery]}" if klass.eql?(Cmdb::Application)
      select_columns = select_cols.present? ? select_cols.join(',') : '*'
      return as_active_records(klass, column_name, column_values, select_columns, select_condition, batch_size) if return_active_record
      as_result_sets(klass, column_name, column_values, select_columns, select_condition, batch_size)
    end

    def as_active_records(klass, column_name, column_values, select_columns, select_condition, batch_size)
      column_values.each_slice(batch_size).each_with_object({}) do |v, res|
        klass.select(select_columns).where(ActiveRecord::Base.send(:sanitize_sql_array, [select_condition, v])).find_each(batch_size: batch_size) { |ins| res[ins.send("#{column_name}")] = ins }
      end
    end

    def as_result_sets(klass, column_name, column_values, select_columns, select_condition, batch_size)
      column_values.each_slice(batch_size).each_with_object({}) do |v, res|
        klass_sql = klass.limit(batch_size).where(ActiveRecord::Base.send(:sanitize_sql_array, [select_condition, v])).select(select_columns).to_sql
        klass.connection.exec_query(klass_sql).each { |ins| res[ins["#{column_name}"]] = ins }
      end
    end
  end
end

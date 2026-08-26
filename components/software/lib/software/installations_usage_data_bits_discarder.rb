# frozen_string_literal: true
module Software
  class InstallationsUsageDataBitsDiscarder
    def initialize(application, is_central_sync_required = false, batch_size = 500)
      @application = application
      @current_date = Time.now.utc.iso8601.to_date
      @is_central_sync_required = is_central_sync_required
      @batch_size = batch_size
    end

    # When last_discovery_date is not present for app installation calculate date diff based on app last_installations_dicovery_date,
    def call
      discard_usage_bits_with_last_discovery_date
      # remove below methods if last_discovery_date is present for all installations.
      discard_usage_bits_with_app_last_installations_discovery_date
      set_last_discovery_date_for_installations
    end

    private

    attr_reader :application, :current_date, :is_central_sync_required

    def scoper
      application.application_installations
    end

    def discard_usage_bits_with_last_discovery_date
      scoper.where('last_discovery_date is not NULL AND usage_data != 0').find_in_batches(batch_size: @batch_size) do |application_installations|
        app_install_ids = application_installations.map(&:id)
        updated_at_datetime = current_datetime
        ActiveRecord::Base.execute(update_query_based_on_installations_last_discovery_date(updated_at_datetime, app_install_ids))
        sync_updated_records_to_central(app_install_ids, updated_at_datetime) if is_central_sync_required
      end
    end

    def discard_usage_bits_with_app_last_installations_discovery_date
      scoper.joins(:application).where('last_discovery_date is NULL AND usage_data != 0 AND last_installations_discovery_date is not NULL').find_in_batches(batch_size: @batch_size) do |application_installations|
        app_install_ids = application_installations.map(&:id)
        updated_at_datetime = current_datetime
        ActiveRecord::Base.execute(update_query_based_on_app_last_installations_discovery_date(updated_at_datetime, app_install_ids))
        sync_updated_records_to_central(app_install_ids, updated_at_datetime) if is_central_sync_required
      end
    end

    def set_last_discovery_date_for_installations
      scoper.where('last_discovery_date is NULL AND usage_data != 0').find_in_batches(batch_size: @batch_size) do |application_installations|
        app_install_ids = application_installations.map(&:id)
        ActiveRecord::Base.execute(update_query_to_set_last_discovery_date(app_install_ids))
      end
    end

    def sync_updated_records_to_central(app_install_ids, updated_at_datetime)
      scoper.where(account_id: application.account_id, id: app_install_ids, updated_at: updated_at_datetime).each do |application_installation|
        application_installation.update_only_to_analytics = true
        application_installation.send(:push_to_central_v2)
      end
    end

    def update_query_based_on_installations_last_discovery_date(updated_at_datetime, app_install_ids)
      "
       UPDATE cmdb_application_installations
       SET usage_data = ((usage_data & (#{Software::ApplicationConstants::USAGE_MASK_CONSTANT} >> DATEDIFF('#{current_date}', last_discovery_date))) << DATEDIFF('#{current_date}', last_discovery_date)),
       last_discovery_date = '#{current_date}',
       updated_at = '#{updated_at_datetime}'
       WHERE account_id = #{application.account_id} AND
       application_id = #{application.id} AND
       id in (#{app_install_ids.join(',')}) AND
       last_discovery_date != '#{current_date}'
      "
    end

    def update_query_based_on_app_last_installations_discovery_date(updated_at_datetime, app_install_ids)
      "
       UPDATE cmdb_application_installations
       INNER JOIN cmdb_applications ON cmdb_application_installations.application_id = cmdb_applications.id and cmdb_application_installations.account_id = cmdb_applications.account_id
       SET usage_data = ((usage_data & (#{Software::ApplicationConstants::USAGE_MASK_CONSTANT} >> DATEDIFF('#{current_date}', last_installations_discovery_date))) << DATEDIFF('#{current_date}', last_installations_discovery_date)),
       last_discovery_date = '#{current_date}',
       cmdb_application_installations.updated_at = '#{updated_at_datetime}'
       WHERE cmdb_applications.account_id = #{application.account_id} AND
       application_id = #{application.id} AND
       cmdb_application_installations.id in (#{app_install_ids.join(',')}) AND
       last_discovery_date is NULL
      "
    end

    def update_query_to_set_last_discovery_date(app_install_ids)
      "
       UPDATE cmdb_application_installations
       SET last_discovery_date = '#{current_date}'
       WHERE account_id = #{application.account_id} AND
       application_id = #{application.id} AND
       id in (#{app_install_ids.join(',')}) AND
       last_discovery_date is NULL
      "
    end

    def current_datetime
      Time.zone.now.utc.strftime('%F %T')
    end
  end
end

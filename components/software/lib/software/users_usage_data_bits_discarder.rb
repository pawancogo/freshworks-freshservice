# frozen_string_literal: true
module Software
  class UsersUsageDataBitsDiscarder
    def initialize(application, app_user_ids = [], is_central_sync_required = false, batch_size = 500)
      @application = application
      @current_date = Time.now.utc.iso8601.to_date
      @is_central_sync_required = is_central_sync_required
      @batch_size = batch_size
      @app_user_ids = app_user_ids
    end

    # When last_discovery_date is not present for app user calculate date diff based on app last_users_dicovery_date,
    def call
      discard_usage_bits_with_last_discovery_date
      # remove below methods if last_discovery_date is present for all users.
      discard_usage_bits_with_app_last_users_discovery_date
      set_last_discovery_date_for_users
    end

    private

    attr_reader :application, :current_date, :is_central_sync_required

    def scoper
      @app_user_ids.present? ? application.application_users.where(user_id: @app_user_ids) : application.application_users
    end

    def discard_usage_bits_with_last_discovery_date
      scoper.where('last_discovery_date is not NULL AND usage_data != 0').find_in_batches(batch_size: @batch_size) do |application_users|
        app_users_ids = application_users.map(&:id)
        updated_at_datetime = current_datetime
        ActiveRecord::Base.execute(update_query_based_on_users_last_discovery_date(updated_at_datetime, app_users_ids))
        sync_updated_records_to_central(app_users_ids, updated_at_datetime) if is_central_sync_required
      end
    end

    def discard_usage_bits_with_app_last_users_discovery_date
      scoper.joins(:application).where('last_discovery_date is NULL AND usage_data != 0 AND last_users_discovery_date is not NULL').find_in_batches(batch_size: @batch_size) do |application_users|
        app_users_ids = application_users.map(&:id)
        updated_at_datetime = current_datetime
        ActiveRecord::Base.execute(update_query_based_on_app_last_users_discovery_date(updated_at_datetime, app_users_ids))
        sync_updated_records_to_central(app_users_ids, updated_at_datetime) if is_central_sync_required
      end
    end

    def set_last_discovery_date_for_users
      scoper.where('last_discovery_date is NULL AND usage_data != 0').find_in_batches(batch_size: @batch_size) do |application_users|
        app_users_ids = application_users.map(&:id)
        ActiveRecord::Base.execute(update_query_to_set_last_discovery_date(app_users_ids))
      end
    end

    def sync_updated_records_to_central(app_users_ids, updated_at_datetime)
      scoper.includes(:user, :sources).where(account_id: application.account_id, id: app_users_ids, updated_at: updated_at_datetime).each do |application_user|
        application_user.send(:push_to_central_v2)
      end
    end

    def update_query_based_on_users_last_discovery_date(updated_at_datetime, app_users_ids)
      "
        UPDATE cmdb_application_users
        SET usage_data = ((usage_data & (#{Software::ApplicationConstants::USAGE_MASK_CONSTANT} >> DATEDIFF('#{current_date}', last_discovery_date))) << DATEDIFF('#{current_date}', last_discovery_date)),
        last_discovery_date = '#{current_date}',
        updated_at = '#{updated_at_datetime}'
        WHERE account_id = #{application.account_id} AND
        application_id = #{application.id} AND
        id in (#{app_users_ids.join(',')}) AND
        last_discovery_date != '#{current_date}'
      "
    end

    def update_query_based_on_app_last_users_discovery_date(updated_at_datetime, app_users_ids)
      "
        UPDATE cmdb_application_users
        INNER JOIN cmdb_applications ON cmdb_application_users.application_id = cmdb_applications.id and cmdb_application_users.account_id = cmdb_applications.account_id
        SET usage_data = ((usage_data & (#{Software::ApplicationConstants::USAGE_MASK_CONSTANT} >> DATEDIFF('#{current_date}', last_users_discovery_date))) << DATEDIFF('#{current_date}', last_users_discovery_date)),
        last_discovery_date = '#{current_date}',
        cmdb_application_users.updated_at = '#{updated_at_datetime}'
        WHERE cmdb_applications.account_id = #{application.account_id} AND
        application_id = #{application.id} AND
        cmdb_application_users.id in (#{app_users_ids.join(',')}) AND
        last_discovery_date is NULL
      "
    end

    def update_query_to_set_last_discovery_date(app_users_ids)
      "
       UPDATE cmdb_application_users
       SET last_discovery_date = '#{current_date}'
       WHERE account_id = #{application.account_id} AND
       application_id = #{application.id} AND
       id in (#{app_users_ids.join(',')}) AND
       last_discovery_date is NULL
      "
    end

    def current_datetime
      Time.zone.now.utc.strftime('%F %T')
    end
  end
end

# frozen_string_literal: true

class Export::CustomReports::Helpers::CommonHelperMethods
  class << self
    def analytics_time_zone(user)
      time_zone = user ? user.time_zone : Account.current.time_zone
      ActiveSupport::TimeZone::MAPPING[time_zone]
    end

    def schedule_for_migration(report)
      report.scheduled_tasks.order(:created_at).first
    end

    def attribute_map_handler(module_name, report_filter, fallback_enabled_account_ids = [])
      init_params = {}
      if report_filter
        si_filter = report_filter.find { |filter| filter[:name] == 'service_item' && filter[:operator] == 'is' }
        init_params[:catalog_item_id] = si_filter[:value] unless si_filter.nil?
      end
      init_params[:fallback_accounts] = fallback_enabled_account_ids
      Export::CustomReports::Helpers::AttributeMapperFactory.create_attribute_mapper(module_name, init_params)
    end

    def fetch_account_admin_user
      account_managers = Account.current.account_managers
      active_user = account_managers.select { |user| user.active }.first
      if active_user.nil?
        non_active_user = account_managers.first
        Rails.logger.info("[RD]: No Active Account Manager for acc #{Account.current.id}, marking first non active account manager as current user #{non_active_user.id}")
        non_active_user
      else
        active_user
      end
    end
  end
end

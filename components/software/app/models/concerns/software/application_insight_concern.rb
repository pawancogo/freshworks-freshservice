module Software::ApplicationInsightConcern
  extend ActiveSupport::Concern
  include Contract::ContractConstants

  TYPE_ID = [
    [:no_usage, 0],
    [:low_usage, 1]
  ]
  USAGE_INSIGHT_TYPES = Hash[TYPE_ID.map { |i| [i[0], i[1]] } ]

  class_methods do
    def generate_usage_insights(account)
      # do not create insights if existing insight is created within last 45 days or in unreviewed state
      insights_join_sql = ActiveRecord::Base.send(:sanitize_sql_array, ['left join cmdb_application_insights on ( DATE_ADD(cmdb_application_insights.created_at, INTERVAL 45 DAY) > ? or cmdb_application_insights.reviewed = ?) and cmdb_contracts.application_id = cmdb_application_insights.application_id and cmdb_application_insights.account_id = cmdb_contracts.account_id', Time.zone.now.to_fs(:db), false])
      # using 45 days before end date as default to generate insights for contracts without notify_before
      account.cmdb_applications.joins('join cmdb_contracts on cmdb_contracts.application_id = cmdb_applications.id and cmdb_contracts.account_id = cmdb_applications.account_id')
      .joins('join cmdb_contract_renewals on cmdb_contracts.id = cmdb_contract_renewals.contract_id and cmdb_contracts.account_id = cmdb_contract_renewals.account_id')
      .joins(insights_join_sql)
      .where(['cmdb_applications.insights_enabled = ? and cmdb_applications.application_type = ? and cmdb_applications.status_id = ? and cmdb_contracts.contract_type = ? and cmdb_contract_renewals.status = ? and history_type = ? and DATE_SUB(cmdb_contract_renewals.end_date,INTERVAL (case when cmdb_contracts.notify_before is null then 45 else cmdb_contracts.notify_before end) DAY) < ? and cmdb_application_insights.application_id is null',
        true, Cmdb::Application::APP_TYPES.key(:saas), Cmdb::Application::STATUS_CODES.key(:managed), TYPE_KEYS_BY_TOKEN[:software], STATUS_KEYS_BY_TOKEN[:active], HISTORY_KEYS_BY_TOKEN[:current], Time.zone.now.to_fs(:db)]).group('cmdb_applications.id').find_each() do |application|
        USAGE_INSIGHT_TYPES.keys.each do |type|
          next unless user_exist_in_usage_type?(application, type)
          create_application_insight(account, application.id, USAGE_INSIGHT_TYPES[type])
        end
      end
    end

    def generate_spend_and_savings(account)
      total_spend(account)
      potential_savings(account)
    end

    def  user_exist_in_usage_type?(application, type)
      # check presence of at least one user in low/zero usage type
      usage_condition = (type == :low_usage) ? low_usage_condition(application.minimum_usage_threshold) : no_usage_condition
      application.application_users.where(usage_condition).exists?
    end

    def low_usage_condition(minimum_usage_threshold)
      sql_query = "(BIT_COUNT(usage_data & #{Software::ApplicationConstants::USAGE_MASK_CONSTANT}) / (case when (DATEDIFF(CURDATE(), first_used) + 1 > 60) then 60 else DATEDIFF(CURDATE(), first_used) + 1 end) * 100) < "
      sql_query << "#{minimum_usage_threshold} "
      sql_query << "and (BIT_COUNT(usage_data & #{Software::ApplicationConstants::USAGE_MASK_CONSTANT}) / (case when (DATEDIFF(CURDATE(), first_used) + 1 > 60) then 60 else DATEDIFF(CURDATE(), first_used) + 1 end) * 100) > 0 and first_used is not null and last_used is not null"
      ActiveRecord::Base.send(:sanitize_sql_array, [sql_query])
    end

    def no_usage_condition
      ActiveRecord::Base.send(:sanitize_sql_array, ['(BIT_COUNT(usage_data & ?) / (case when (DATEDIFF(CURDATE(), first_used) + 1 > 60) then 60 else DATEDIFF(CURDATE(), first_used) + 1 end) * 100) = 0 and first_used is not null and last_used is not null', Software::ApplicationConstants::USAGE_MASK_CONSTANT])
    end

    def create_application_insight(account, application_id, type_id)
      begin
        account.cmdb_application_insights.create!(application_id: application_id, type_id: type_id)
      rescue => e
        Rails.logger.error("Creating application insight failed. Error:#{e.message}, application_id:#{application_id}, account_id:#{account.id}")
      end
    end

    def application_scoper
      Cmdb::Application
    end

    def contract_scoper
      Cmdb::Contract.active
    end

    def renwal_items_scoper
      contract_scoper.joins('INNER JOIN cmdb_contract_renewal_items line_item ON (cmdb_contract_renewals.account_id = line_item.account_id AND cmdb_contract_renewals.id = line_item.renewal_id)')
    end

    def insights_scoper
      Cmdb::ApplicationInsight.where(reviewed: false)
    end

    def compliance_apps
      application_scoper.joins('LEFT JOIN cmdb_application_categories ON (cmdb_application_categories.account_id = cmdb_applications.account_id AND cmdb_application_categories.id = cmdb_applications.category_id)')
      .joins('INNER JOIN cmdb_application_users ON (cmdb_application_users.account_id = cmdb_applications.account_id AND cmdb_application_users.application_id = cmdb_applications.id)')
      .joins('INNER JOIN users ON (users.account_id = cmdb_application_users.account_id AND users.id = cmdb_application_users.user_id)')
      .where('cmdb_applications.insights_enabled = ? AND users.deleted = 1 AND status_id = ?', true, Cmdb::Application::STATUS_CODES.key(:managed))
      .limit(Software::ApplicationInsightConstants::INDEX_LIMIT)
    end

    def usage_insights_apps(apply_limit = true)
      insights_scoper.joins('INNER JOIN cmdb_applications ON (cmdb_applications.id = cmdb_application_insights.application_id AND cmdb_applications.account_id = cmdb_application_insights.account_id)')
      .joins('INNER JOIN cmdb_application_users ON (cmdb_application_users.application_id = cmdb_applications.id AND cmdb_application_users.account_id = cmdb_applications.account_id)')
      .joins('LEFT JOIN cmdb_application_categories ON (cmdb_application_categories.id = cmdb_applications.category_id AND cmdb_application_categories.account_id = cmdb_applications.account_id)')
      .where('cmdb_applications.status_id = ?', Cmdb::Application::STATUS_KEYS_BY_LABELS[:managed])
      .select(ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_application_insights.id, cmdb_application_insights.application_id, type_id, cmdb_applications.name as application_name, cmdb_application_categories.name as application_category, cmdb_applications.directory_ref_id, #{usage_users_select_query}"]))
      .group(:application_id, :type_id).having('user_count > 0').limit(apply_limit ? Software::ApplicationInsightConstants::INDEX_LIMIT : nil).order(application_id: :desc)
    end

    def usage_users_select_query
      "(case type_id when 0 then sum(case when #{Cmdb::ApplicationInsight::no_usage_condition} then 1 end) else sum(case when #{Cmdb::ApplicationInsight::low_usage_condition('cmdb_applications.minimum_usage_threshold')} then 1 end) end) as user_count"
    end

    def operational_insights
      # Active contract status ==> 4
      application_scoper.joins('LEFT JOIN cmdb_application_categories cat ON (cmdb_applications.account_id = cat.account_id AND cmdb_applications.category_id = cat.id)')
      .joins('LEFT JOIN cmdb_contracts con ON (cmdb_applications.account_id = con.account_id AND cmdb_applications.id = con.application_id)')
      .joins('LEFT JOIN cmdb_contract_renewals renewals ON (con.account_id = renewals.account_id AND con.id = renewals.contract_id)')
      .where('cmdb_applications.insights_enabled = ? AND status_id = ?', true, Cmdb::Application::STATUS_CODES.key(:managed))
      .select('cmdb_applications.id AS application_id', 'cmdb_applications.name AS application_name', 'cmdb_applications.directory_ref_id', 'cat.name AS application_category', 'ifnull(find_in_set(\'4\' ,group_concat(distinct renewals.status)), 0) as active_license_count')
      .group('cmdb_applications.id')
      .having('active_license_count < 1')
      .order('cmdb_applications.id desc')
      .limit(Software::ApplicationInsightConstants::INDEX_LIMIT)
    end

    def apps_utilization(apps)
      return [] if apps.blank?
      licenses_info = contract_scoper
        .joins('INNER JOIN cmdb_contract_renewal_items line_item ON (cmdb_contract_renewals.account_id = line_item.account_id AND cmdb_contract_renewals.id = line_item.renewal_id)')
        .where('line_item.allocation_type = ? AND cmdb_contracts.application_id in (?)', Cmdb::Application::ALLOCATION_TYPE.key(:limit_users), apps)
        .group('cmdb_contracts.application_id')
        .select(" cmdb_contracts.application_id AS application_id,
                  SUM(line_item.item_count) AS licenses_purchased,
                  SUM(CASE WHEN line_item.pricing_model = #{Contract::ContractConstants::PRICING_MODEL_KEYS_BY_TOKEN[:per_unit]} THEN (line_item.cost * line_item.item_count) ELSE line_item.cost END) AS amount_spent,
                  GROUP_CONCAT(cmdb_contracts.billing_cycle) AS concatinated_billing_cycle,
                  SUM(CASE WHEN line_item.item_count IS NULL THEN 1 END) AS unlimited_license")
      result = {}
      licenses_info.map do |license_info|
        result[license_info.application_id] = {
          licenses_purchased: (license_info.licenses_purchased || 0),
          amount_spent: (license_info.amount_spent || 0),
          billing_cycle: calculate_billing_cycle(license_info.concatinated_billing_cycle),
          is_unlimited: license_info.unlimited_license ? true : false
        }
      end
      result
    end

    def calculate_billing_cycle(concatinated_billing_cycle)
      billing_cycle_array = concatinated_billing_cycle.split(',')
      return (billing_cycle_array.uniq.count == 1) ? billing_cycle_array[0].to_i : nil
    end

    def app_vs_contract_value(account, app_ids)
      { }.tap do |hsh|
        renwal_items_scoper.where('line_item.allocation_type = ? AND cmdb_contracts.application_id IN (?) AND cmdb_contracts.account_id = ?', Cmdb::Application::ALLOCATION_TYPE.key(:limit_users), app_ids, account.id).group('cmdb_contracts.application_id')
          .select('cmdb_contracts.application_id as application_id, SUM(cmdb_contract_renewals.cost) AS contract_value')
          .each { |item| hsh[item[:application_id]] = item[:contract_value].to_f }
      end
    end

    def app_cost_savings(apps_util_info, app_id, user_count)
      return 0 if apps_util_info[app_id].blank? || apps_util_info[app_id][:is_unlimited]
      cost = (apps_util_info[app_id][:licenses_purchased] > 0) ? (apps_util_info[app_id][:amount_spent] / apps_util_info[app_id][:licenses_purchased]) : apps_util_info[app_id][:amount_spent]
      (cost * user_count).round
    end

    def total_spend(account)
      result = renwal_items_scoper.joins(:cmdb_application)
        .where('line_item.allocation_type = ? AND cmdb_applications.status_id = ? AND cmdb_contracts.account_id = ?', Cmdb::Application::ALLOCATION_TYPE.key(:limit_users), Cmdb::Application::STATUS_KEYS_BY_LABELS[:managed], account.id)
        .select('SUM(cmdb_contract_renewals.cost) AS current_spend').first
      current_spend = result.nil? ? 0 : result[:current_spend].to_f
      set_redis_key(account.id, :current_spend, current_spend)
    end

    def potential_savings(account)
      total_savings = 0
      usage_insights_apps(false).find_in_batches(batch_size: Software::ApplicationInsightConstants::INDEX_LIMIT) do |fetched_insights_apps|
        total_savings += apps_batch_savings(fetched_insights_apps, apps_utilization(fetched_insights_apps.map(&:application_id)))
      end
      set_redis_key(account.id, :potential_savings, total_savings)
    end

    def apps_batch_savings(fetched_insights_apps, apps_util_info)
      savings = 0
      fetched_insights_apps.each do |app|
        savings += app_cost_savings(apps_util_info, app[:application_id], app[:user_count])
      end
      savings
    end

    def set_redis_key(account_id, key, value)
      BaseRedis.add_to_hash(Redis::RedisKeys.key(:saas_cost_insights, account_id), key, value)
    end
  end
end

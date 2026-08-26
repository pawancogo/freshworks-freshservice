# frozen_string_literal: true
class ProcessPlanMismatchReport < BaseWorker
  sidekiq_options queue: :plan_mismatch_report

  ADDON_IDS = %w(freddy_copilot business_agents)
  VALID_STATUS = %w(non_renewing active)
  def perform(args)
    construct_csv = []
    Sharding.run_on_all_replicas do
      begin
        AccountIterator.each(joins: :subscription, conditions: ["subscriptions.state IN ('active')"] ) do |account|
          response = construct_csv_response_list(account)
          construct_csv << response if response.is_a?(Array)
        end
      rescue Exception => e
        Rails.logger.error("Error while generating plan mismatch report: #{Account.current&.id} : #{e.message} : #{e.backtrace}")
        NewRelic::Agent.notice_error(e, {custom_params: {description: "Error occurred during plan mismatch report .\n#{e.message}"}})
      end
    end
    send_email(construct_csv)
  end

  private

  def construct_csv_response_list(account)
    begin
      db_subscription = account.subscription_from_cache
      cb_subscription = cb_subscription_response
      db_plan = db_subscription.subscription_plan.canon_name.to_s + '_' + db_subscription.billing_period
      return db_construct_csv(account, db_plan, db_subscription) + cb_construct_csv(cb_subscription) if subscription_mismatch?(account, cb_subscription, db_subscription, db_plan)
    rescue Exception => e
      Rails.logger.error("Error while generating plan mismatch report: #{e.message} : #{e.backtrace}")
      Account.reset_current_account
    end
  end

  def db_construct_csv(account, db_plan, db_subscription)
    [account.id, db_plan, db_subscription.state, {full_time_agents: account.full_time_agents.count, subscribed_agents: db_subscription.agent_limit}.inspect, {used: account.business_agent_count.to_i, subscribed: account.subscribed_business_agent_licenses}.inspect, {used: account.used_co_pilot_count, subscribed: account.co_pilot_lic_count.to_i}.inspect, {used: fr_project_used_license_count, subscribed: account.subscription.requester_pm_total_licenses.to_i}.inspect]
  end

  def cb_construct_csv(cb_subscription)
    [cb_subscription.dig(:subscription, :plan_id), cb_subscription.dig(:subscription, :status), cb_subscription.dig(:subscription, :plan_quantity), cb_addon_quantity('business_agents', cb_subscription.dig(:subscription, :addons)), cb_addon_quantity('freddy_copilot', cb_subscription.dig(:subscription, :addons)).to_i, cb_addon_quantity('fr_project', cb_subscription.dig(:subscription, :addons)).to_i]
  end

  def mismatched_plan?(account, cb_addons, db_plan, cb_plan)
    !(db_plan == cb_plan && !addon_mismatch?(account, cb_addons) || fr_project_licenses_mismatch?(account, cb_addons))
  end

  def state_matched?(cb_state)
    VALID_STATUS.include?(cb_state.to_s)
  end

  def addon_mismatch?(account, cb_addons)
    ADDON_IDS.each do |addon_id|
      return true if quantity_mismatch(addon_id, account, cb_addons)
    end
    false
  end

  def subscription_mismatch?(account, cb_subscription, db_subscription, db_plan)
    agent_mismatched = agent_mismatch?(db_subscription.agent_limit, cb_subscription.dig(:subscription, :plan_quantity))
    mismatched_plan?(account, cb_subscription.dig(:subscription, :addons), db_plan, cb_subscription.dig(:subscription, :plan_id)) || agent_mismatched || !state_matched?(cb_subscription.dig(:subscription, :status))
  end

  def cb_subscription_response
    Billing::Service::SubscriptionService.retrieve_subscription.deep_symbolize_keys
  end

  def quantity_mismatch(addon_id, account, cb_addons)
    case addon_id
    when 'freddy_copilot'
      account.co_pilot_lic_count.to_i != cb_addon_quantity(addon_id, cb_addons)
    when 'business_agents'
      account.subscribed_business_agent_licenses.to_i > cb_addon_quantity(addon_id, cb_addons)
    else
      return false
    end
  end

  def cb_addon_quantity(addon_id, cb_addons)
    addon = cb_addons&.find { |a| a[:id].to_s.include?(addon_id) }
    addon ? addon[:quantity].to_i : 0
  end

  def fr_project_licenses_mismatch?(account, cb_addons)
    total_license = account.subscription.requester_pm_total_licenses.to_i
    fr_project_used_license_count.to_i > total_license || total_license != cb_addon_quantity('fr_project', cb_addons).to_i
  end

  def requester_pm_license_users_redis_key
    Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: Account.current.id }
  end

  def fr_project_used_license_count
    BaseRedis.smembers(requester_pm_license_users_redis_key).length
  end

  def agent_mismatch?(db_agent, cb_agent)
    db_agent.to_i > cb_agent.to_i
  end

  def send_email(construct_csv)
    begin
      result_csv = CSVBridge.generate do |csv|
        csv << ['Account ID', 'FS Plan Name', 'FS Status', 'FS Agent Count', 'FS Business Agents', 'FS Freddy AI Copilot', 'CB Project Only Users', 'CB Plan Name', 'CB Status', 'CB Agent Count', 'CB Business Agents', 'CB Freddy AI Copilot', 'FS Project_Only_Users']
        construct_csv.each { |k| csv << k }
      end
      mail_args = {to: EmailHelper::PRICING_TEAM + ',srithar.raju@freshworks.com', cc: '', subject: 'Plan And Addon Mismatch Accounts', content: 'Attached is the CSV data of Plan/Addon mismatch data'}
      mail_args[:csvs] = {'plan_mismatched.csv' => result_csv}
      CustomMailer.post(mail_args).deliver_custom
    rescue => e
      Rails.logger.error("Error while creating email content: #{e.message}")
    end
  end
end

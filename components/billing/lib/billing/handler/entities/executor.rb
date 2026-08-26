# frozen_string_literal: true
module Billing::Handler::Entities
  class Executor
    attr_reader :params

    def initialize(params:)
      @params = params
      @subscription = Account.current.subscription
      @counter = 0
      # addons from cb
      @existing_addons = params[:subscription][:addons]&.deep_dup || []
      @db_existing_addons = Account.current.addons.to_a.dup
      @resync = false
      @feature_synced = false
    end

    def call
      ActiveRecord::Base.transaction do
        begin
          success = push_to_ubx
          push_to_freshservice if success
          ubx_update_amount if params[:amount_changed]
          Billing::Service::CloudChangeService.new(cloud_change_helper).call if valid_cloud_change?
        rescue Exception => e
          NewRelic::Agent.notice_error("Error while executing resync call: #{Account.current.id} Error: #{e}\nMessage: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}")
          raise ActiveRecord::Rollback
        end
      end
      Account.current.clear_account_features_cache if @feature_synced
    end

    private

    def push_to_ubx
      begin
        # no_push_to_ubx: temporary check to stop pushing subscription changes to ubx->chargebee as the code is not stable in prod yet.
        return true if !resync || no_push_to_ubx?
        Rails.logger.tagged("Executor-Entities-results:#{Account.current.id}") { Rails.logger.info("construct_ubx_args : #{construct_ubx_args}") }
        Billing::UbxWrapper::new(construct_ubx_args.merge(end_of_term: false, replace_addon_list: true, product_misc: JSON.generate({ skip_validation: true, skip_offline_validation: true })), Ubx::Constants::ENDPOINTS[:subscription] % { ubx_subscription_id: @subscription.ubx_subscription_id }, :post).perform
      rescue => e
        Rails.logger.tagged("Resync-worker-EntitiesMismatch") { Rails.logger.error("Error while hitting UBX Account_id: #{Account.current.id} Error: #{e}\nMessage: #{e.message}\nBacktrace:\n#{e.backtrace.join("\n")}") }
        SubscriptionNotifier.subscription_resync_failure(Account.current, "event: #{params[:event_type]} Error: #{e.message}", construct_ubx_args)
        false
      end
    end

    def construct_resync_values
      construct_sync_resync_params[:resync]
    end

    def construct_sync_resync_params
      @construct_sync_resync_params ||= process_params.each_with_object({resync: {}, non_sync: {}}) do |(k, v), result|
        key = v[:resync] ? :resync : :non_sync
        case k
        when :requester_pm_licenses, :assets, :business_agents, :copilot, :sandbox, :fsitim
          v[:result].each do |addon|
            construct_addon(addon, result[key])
            @counter += 1
          end
        else
          result[key][:plan_quantity] = v[:result][:agent_limit] # when key is agent
        end
      end
    end

    def construct_ubx_args
      @construct_ubx_args ||= construct_resync_values.deep_dup.tap do |result|
        result.merge!(construct_sync_resync_params[:non_sync])
        @existing_addons.each do |f|
          construct_addon(f, result)
          @counter += 1
        end
      end
    end

    def construct_addon(addon, result)
      result["addons[id][#{@counter}]"] = addon[:id]
      result["addons[quantity][#{@counter}]"] = addon[:quantity]
      result["addons[unit_price][#{@counter}]"] = addon[:unit_price] if addon[:unit_price]
    end

    def process_params
      @process_params ||= begin
                            Ubx::Constants::ENTITIES_HANDLER.each_with_object({}) do |(k, v), result|
                              options = {}
                              options[:old_subscription] = load_old_subscription if k == :assets && params[:old_subscription].present?
                              options[:cloud_change_helper] = cloud_change_helper.hash_dump if valid_cloud_change?
                              result[k] = v.new(params: params[:subscription], existing_addons: @existing_addons, options: options).perform
                              @resync |= result[k][:resync]
                              Rails.logger.tagged("Executor-Entities-results:#{Account.current.id}") { Rails.logger.info("#{k}: #{result[k]}") }
                            end
                          end
    end

    def load_old_subscription
      @loaded_old_subscription ||= Psych.load(params[:old_subscription])
    end

    def push_to_freshservice
      process_params.each_key do |k|
        case k
        when :assets
          @subscription.asset_addons = process_params[k][:result]
          @subscription.asset_size = process_params[k][:asset_size]
          @subscription.unlimited_asset_plan = true if process_params[k][:asset_size].nil?
        when :requester_pm_licenses
          @subscription.fr_project_addon = process_params[k][:result]&.first || {}
        when :agents
          process_params[k][:result].each do |sub_attrs, v|
            @subscription.safe_send("#{sub_attrs}=", v)
          end
        end
      end
      save_and_log_model_errors
    end

    def resync
      construct_resync_values
      @resync
    end

    def initiate_feature_sync
      @feature_synced = Billing::InitiateFeatureSync.new(params: feature_sync_params, options: { subscription: @subscription, existing_addons: @db_existing_addons, old_subscription: load_old_subscription }).perform
    end

    def adhoc_subscription_update_callback
      BaseRedis.remove_key(issued_requesters_key) unless @subscription.fr_project_plan? && Account.current.features_included?(:fr_project)
    end

    def issued_requesters_key
      Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: Account.current.id }
    end

    def feature_sync_params
      subscription_params = chargebee_params.dup
      subscription_params[:addons] = addons_by_ids
      subscription_params
    end

    # altering params instead of dup, so if we want params post initiate_feature_sync, make necessary changes here
    def chargebee_params
      params[:subscription][:addons] = construct_addons
      params[:subscription]
    end

    def construct_addons
      @construct_addons ||= [].tap do |addons|
        process_params.except(:agents).each { |_, value| addons.push(*value[:result]) if value[:result].present? }
        addons.push(*@existing_addons)
      end
    end

    def addons_by_ids
      construct_addons&.index_by do |addon|
        if addon[:id]&.start_with?(/#{Ubx::Constants::ADDON_ID_REGEX}_/)
          addon[:id].split('_')[1]
        elsif addon[:id]&.start_with?(/#{Ubx::Constants::FSITIM_ADDON_ID_REGEX}_/)
          "#{Ubx::Constants::FSITIM_PREFIXADDON_REGEX}_#{addon[:id].match(/^fsitim_([^_]+)_/)[1]}"
        else
          regex = Ubx::Constants::ADDON_ID_REGEX if addon[:id]&.include?(Ubx::Constants::ADDON_ID_REGEX)
          regex = Ubx::Constants::GRANDFATHERING_ADDON_REGEX if addon[:id]&.include?(Ubx::Constants::GRANDFATHERING_ADDON_REGEX)
          regex ? addon[:id].sub(/#{Regexp.escape("_#{regex}")}.*/m, '') : addon[:id]
        end
      end || {}
    end

    def save_and_log_model_errors
      @subscription.skip_entity_limit_validation = true if valid_cloud_change?
      if @subscription.save
        adhoc_subscription_update_callback
        initiate_feature_sync if params.key?(:old_subscription) # backward compatibility
      else
        tag_name = 'Resync-worker-EntitiesMismatch-subscription-error'
        if @subscription.plan_id == ::SubscriptionPlan::SUBSCRIPTION_PLANS_ID_BY_PLAN[:sprout]
          tag_name = 'Resync-worker-Sprout-EntitiesMismatch-subscription-error'
        else
          SubscriptionNotifier.subscription_resync_failure(Account.current, "event: #{params[:event_type]} Error: #{@subscription.errors.messages.inspect}", params)
        end
        Rails.logger.tagged(tag_name) { Rails.logger.error("Error while saving subscription Account_id: #{Account.current.id} ErrorMessage: #{@subscription.errors.messages.inspect}") }
      end
    end

    def ubx_update_amount
      SidekiqWorker.enqueue(Billing::UpdateAmountWorker, {})
    end

    def no_push_to_ubx?
      BaseRedis.key_exists?(Itil::RedisKeys::NO_PUSH_TO_UBX)
    end

    def valid_cloud_change?
      defined?(@valid_cloud_change) ? @valid_cloud_change : @valid_cloud_change = false
    end

    def cloud_change_helper
      @cloud_change_helper ||= Billing::Helper::CloudTypeChangeHelper.new(load_old_subscription, params.dig(:subscription, :plan_id))
    end
  end
end

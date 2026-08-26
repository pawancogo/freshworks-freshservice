# frozen_string_literal: true
module ConfigConcerns
  module Callbacks
    extend ActiveSupport::Concern
    include Workload::ConfigHelper

    # Dynamic feature_update callback configuration
    # Maps config types to their corresponding feature classes and callback conditions
    CONFIG_TO_FEATURE_MAPPING = {
      skill: {
        feature_name: :skill_based_routing,
        condition: :skill_config_changed?,
        callback_args: -> (config) { { enabled: config[:enabled]} }
      }
    }.freeze

    CONFIG_CALLBACKS = {
      before: {
        save: {
          workload_management: {
            methods: %i[set_last_turn_off_date delete_workflow_mappings],
            on: %i[create update],
            condition: :workload_turned_off?
          },
          freddy: {
            on: %i[update],
            methods: %i[update_insights_enablement_time],
            condition: :config_type_freddy?
          },
          predictive_intelligence: {
            on: %i[create update],
            methods: %i[update_sts_enablement_time],
            condition: :config_type_predictive_intelligence?
          }
        }
      },
      after: {
        commit: {
          workload_management: {
            methods: %i[seed_wlm_data disable_wlm],
            on: %i[create update],
            condition: :config_type_workload?
          },
          freddy: {
            on: %i[create update],
            methods: %i[freddy_insights_callbacks],
            condition: :config_type_freddy?
          },
          predictive_intelligence: {
            on: %i[create update],
            methods: %i[predictive_intelligence_callbacks],
            condition: :config_type_predictive_intelligence?
          },
          handle_feature_update_for_config: {
            methods: %i[trigger_dynamic_feature_callbacks],
            on: %i[update],
            condition: :dynamic_feature_callback?
          },
          skill: {
            methods: %i[send_skill_routing_email_notifications schedule_computation_delay_check],
            on: %i[update],
            condition: :config_type_skill?
          },
          time_tracking: {
            methods: %i[enqueue_stop_timers_for_disabled_statuses],
            on: %i[update],
            condition: :config_type_time_tracking?
          }
        }
      }
    }

    FREDDY_CONFIG_CALLBACKS = {
      freddy_sync_bots:-> { Account.current.freddy_sync_bots },
      conv_analytics_feature_sync:-> { Account.current.conv_analytics_feature_sync if freddy_insight_setting_updated? },
      send_freddy_insight_setting_metric:-> { send_freddy_insight_setting_metric },
      configure_insights_privilege:-> { Account.current.configure_insights_privilege if freddy_insight_setting_updated? },
      kbase_insights_onboarder:-> { Solution::KnowledgeCue::KbaseInsightsOnboarder.new(freddy_config: self).call }
    }.freeze

    included do
      CONFIG_CALLBACKS.each do |callback_hook, callbacks|
        callbacks.each do |callback_type, values|
          values.each do |_key, options|
            options[:methods].each do |callback_method|
              set_callback callback_type, callback_hook, callback_method, on: options[:on], if: -> { send(options[:condition]) }
            end
          end
        end
      end
      after_commit :handle_assignment_policy_activation, on: :update, if: :config_type_skill?
      # after_commit :seed_wlm_data, if: :workload_enabled?
      # after_commit :disable_wlm, if: :workload_disabled?
      # before_save :set_last_turn_off_date, if: :workload_turned_off?
    end

    # sts_enablement_time is used to store the time when the similar incident suggester is toggled on.
    def update_sts_enablement_time
      return unless similar_incident_suggester_toggled_on?
      time_config = {
        'ticket_response_suggestion' => {
          'similar_incidents' => {
            'sts_enablement_time' => current_time_ms
          }
        }
      }
      self.config = (config || {}).with_indifferent_access.deep_merge(time_config)
    end

    def similar_incident_suggester_toggled_on?
      return false if changes['config'].blank?
      old_config = (changes['config'].first || {}).with_indifferent_access
      new_config = (changes['config'].last || {}).with_indifferent_access
      old_state = old_config.dig('ticket_response_suggestion', 'similar_incidents', 'state')
      new_state = new_config.dig('ticket_response_suggestion', 'similar_incidents', 'state')
      new_state && old_state != new_state
    end

    def update_insights_enablement_time
      return unless freddy_insights_toggled_on?
      self.config = config.deep_merge(insights_enablement_time: current_time_ms)
    end

    def current_time_ms
      (Time.now.to_f * 1000).to_i
    end

    # Only true when freddy_insights value actually changed to true (toggled on).
    # This prevents insights_enablement_time from being updated when other config keys are updated.
    def freddy_insights_toggled_on?
      return false if changes['config'].blank?
      old_config = (changes['config'].first || {}).with_indifferent_access
      new_config = (changes['config'].last || {}).with_indifferent_access
      old_freddy_insights = old_config['freddy_insights']
      new_freddy_insights = new_config['freddy_insights']
      old_freddy_insights != new_freddy_insights && new_freddy_insights
    end

    def config_type_freddy?
      config_type.eql?(::Config::TYPES[:freddy])
    end

    def config_type_predictive_intelligence?
      config_type.eql?(::Config::TYPES[:predictive_intelligence])
    end

    def config_type_skill?
      config_type.eql?(::Config::TYPES[:skill])
    end

    def config_type_time_tracking?
      config_type.eql?(::Config::TYPES[:time_tracking])
    end

    def handle_assignment_policy_activation
      if skill_computation_completed?
        activate_assignment_policies
      elsif skill_toggled_off?
        deactivate_assignment_policies
      end
    end

    def freddy_insights_callbacks
      FREDDY_CONFIG_CALLBACKS.each do |name, cb|
        instance_exec(&cb)
      rescue => e
        Rails.logger.error("Freddy Insights Callback '#{name}' failed: #{e.class} - #{e.message}")
        Rails.logger.error(e.backtrace.join("\n"))
      end
    end

    def predictive_intelligence_callbacks
      Account.current.freddy_sync_bots
    end

    def send_freddy_insight_setting_metric
      return unless freddy_insight_setting_updated?
      VirtualAgent::Metrics.new(type: 'freddy_insights', params: {enabled: config['freddy_insights']},  source: :freshservice).call
    end

    def send_skill_routing_email_notifications
      return unless transaction_include_any_action?([:update])

      SkillCore::ConfigHelper.send_email_notifications_to_admins(previous_changes)
    end

    def freddy_insight_setting_updated?
      return false if previous_changes['config'].blank?
      previous_changes['config'].first['freddy_insights'] != previous_changes['config'].last['freddy_insights']
    end

    def dynamic_feature_callback?
      return false unless valid_transaction_for_callback?
      return false unless callback_config

      condition = callback_config[:condition]
      condition ? public_send(condition) : true
    end

    def schedule_computation_delay_check
      return unless transaction_include_any_action?([:update])

      SkillCore::ConfigHelper.schedule_computation_delay_notification(previous_changes)
  end

    def trigger_dynamic_feature_callbacks
      feature_instance = get_feature_instance(callback_config[:feature_name])
      return unless feature_instance

      args = prepare_callback_args(callback_config)
      feature_instance.push_feature_update_to_central(args)
    rescue StandardError => e
      Rails.logger.error("Dynamic feature callback failed for account - #{Account.current.id} - #{config_type_symbol}: #{e.class} - #{e.message}")
    end

    # Condition methods for specific config types
    def skill_config_changed?
      old_config, new_config = parse_config_changes

      old_config[:enabled] != new_config[:enabled]
    end

    private

    def valid_transaction_for_callback?
      transaction_include_any_action?([:update]) && config_previously_changed? && config_type_symbol.present?
    end

    def config_type_symbol
      @config_type_symbol ||= Config::TYPES.key(config_type)
    end

    def callback_config
      @callback_config ||= CONFIG_TO_FEATURE_MAPPING[config_type_symbol]
    end

    def get_feature_instance(feature_name)
      Account.current.features.public_send(feature_name) if Account.current.features_included?(feature_name)
    end

    def prepare_callback_args(callback_config)
      return {} unless callback_config[:callback_args]

      current_config_data = (config || {}).with_indifferent_access
      callback_config[:callback_args].call(current_config_data)
    end

    def activate_assignment_policies
      SidekiqWorker.enqueue(IntelligentAssignment::PolicyActivationWorker, { active: true })
    end

    def deactivate_assignment_policies
      SidekiqWorker.enqueue(IntelligentAssignment::PolicyActivationWorker, { active: false })
    end

    def skill_computation_completed?
      old_config, new_config = parse_config_changes
      (!old_config[:is_computation_done] && new_config[:is_computation_done]) && new_config[:enabled]
    end

    def skill_toggled_off?
      old_config, new_config = parse_config_changes
      old_config[:enabled] && !new_config[:enabled]
    end

    def parse_config_changes
      previous_changes['config'].map { |c| (c || {}).with_indifferent_access }
    end

    def enqueue_stop_timers_for_disabled_statuses
      return unless Account.current.advanced_time_tracking? && previous_changes['config'].present?

      old_config, new_config = parse_config_changes

      TimeTrackingConfigConstants::VALID_MODULES.each do |module_name|
        enqueue_stop_timers_worker(module_name, old_config, new_config)
      end
    rescue => e
      Rails.logger.error("Failed to enqueue timer stop for disabled statuses: #{e.message}")
    end

    def enqueue_stop_timers_worker(module_name, old_config, new_config)
      module_config_key = "#{module_name}_time_entry_configs"

      old_statuses = old_config.dig(module_config_key, 'disable_time_tracking_by_status_ids') || []
      new_statuses = new_config.dig(module_config_key, 'disable_time_tracking_by_status_ids') || []
      newly_disabled = new_statuses - old_statuses

      return if newly_disabled.empty?

      SidekiqWorker.enqueue(
        TimeTracking::StopTimersForDisabledStatusesWorker,
        { module_name: module_name, status_ids: newly_disabled,
          account_id: Account.current.id, user_id: User.current.id }
      )

      Rails.logger.info("Enqueued timer stop worker for #{module_name}, statuses: #{newly_disabled}")
    end
  end
end

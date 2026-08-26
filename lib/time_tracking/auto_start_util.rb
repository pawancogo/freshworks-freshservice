# frozen_string_literal: true

module TimeTracking
  module AutoStartUtil
    include ::Redis::RedisKeys

    def remove_first_time_visit_key
      ::BaseRedis.remove_key(first_time_visit_redis_key)
    end

    def set_first_time_visit_key
      ::BaseRedis.set_key(first_time_visit_redis_key, true)
    end

    def first_time_visit_key_exists?
      ::BaseRedis.key_exists?(first_time_visit_redis_key)
    end

    def first_time_visit?
      Account.current.advanced_time_tracking? && current_user_is_assigned_agent? && time_entry_actions_allowed? && !first_time_visit_key_exists?
    end

    private

    # to handle controller and model. Controller will have @item and model will be using self.
    def current_object
      @item || self
    end

    def current_user_is_assigned_agent?
      current_object.responder&.current?
    end

    def time_entry_actions_allowed?
      return false if time_tracking_configs.blank?

      module_configs[:auto_start_timer] && !module_configs[:disable_time_tracking_by_status_ids].include?(current_object.status)
    end

    def time_entry_creation_allowed?
      return true if time_tracking_configs.blank? || module_configs.blank?

      disabled_statuses = module_configs[:disable_time_tracking_by_status_ids] || []
      disabled_statuses.exclude?(current_object.status)
    end

    def time_tracking_configs
      @time_tracking_configs ||= ::Config.time_tracking_config.deep_symbolize_keys
    end

    def module_configs
      @module_configs ||= time_tracking_configs["#{module_name}_time_entry_configs".to_sym]
    end

    def module_name
      @module_name ||= current_object.class.to_s.demodulize.downcase
    end

    def first_time_visit_redis_key
      @first_time_visit_redis_key ||= ::Redis::RedisKeys::FIRST_TIME_VISIT_BY_ASSIGNED_AGENT % {
        account_id:  Account.current.id,
        display_id: current_object.display_id,
        module_name: module_name
      }
    end
  end
end

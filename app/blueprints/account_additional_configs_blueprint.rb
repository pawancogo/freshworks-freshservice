# frozen_string_literal: true
class AccountAdditionalConfigsBlueprint < ApplicationBlueprint
  include Itil::RedisKeys

  view :config_export do
    field(:features) { |_obj| Account.current.feature_list_from_cache - %i[sandbox sandbox_display] }
    field(:flags) { |_obj| Account.current.flags.keys.map(&:to_sym) - %i[na_region_signup personalized_onboarding questionnaire_setup_mandatory grow_usr_act_mandate] } # removing new signup production only temp flags
    field(:agent_limit) { |_obj| Account.current.subscription.agent_limit }
    field(:addons) do |_obj| Account.current.addons_from_cache.map do |_addon_name, addon_hash|
                                  {
                                    subscription_addon_id: addon_hash[:addon_object].id,
                                    quantity: addon_hash[:quantity]
                                  }
                                end
    end
    field(:configs) { |_obj| export_configs }
    field(:redis_keys) { |_obj| export_redis_keys }
  end

  def self.export_configs
    supported_configs = Account.current.configs.where(config_type: Config::TYPES[:sla_policy])
    ConfigBlueprint.render_as_hash(supported_configs, view: :config_export)
  end

  def self.export_redis_keys
    { 'BUSINESS_RULES_MAX_LIMIT' => fetch_redis_value(BUSINESS_RULES_MAX_LIMIT),
      'SLA_LIMIT' => fetch_redis_value(SLA_LIMIT),
      'USED_CO_PILOT_LICENSE_COUNT' => fetch_redis_value(USED_CO_PILOT_LICENSE_COUNT),
    }
  end

  def self.fetch_redis_value(key)
    BaseRedis.get_key(key % { account_id: Account.current.id })
  end
end

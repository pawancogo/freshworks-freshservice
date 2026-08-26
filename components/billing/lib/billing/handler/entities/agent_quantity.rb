# frozen_string_literal: true
module Billing::Handler::Entities
  class AgentQuantity
    attr_reader :params, :db_agents, :cloud_change_helper

    def initialize(params:, existing_addons: [], options: {})
      @params = params
      @subscription = Account.current.subscription_from_cache
      @resync = false
      @subscription_attributes = {}
      @cloud_change_helper = options[:cloud_change_helper] || {}
    end

    def perform
      return response unless params[:plan_quantity]
      populate_agent_limit
      response
    end

    def populate_errors
      (sprout_plan? && params[:plan_quantity] > Subscription::AGENTS_FOR_FREE_PLAN) ? I18n.t('activerecord.errors.ubx.sprout_agent_quantity') : I18n.t('activerecord.errors.ubx.entities_count',  count: db_agents, entity: I18n.t('js_translations.downgrade_policy.agents') )
    end

    class << self
      def downgrade?(config_hash, subscription)
        config_hash[:agent_limit].to_i < subscription.agent_limit.to_i
      end

      def agent_limit(subscription_changes)
        subscription_changes.dig(:plan_quantity)
      end
    end

    private

    def populate_agent_limit
      @subscription_attributes[:agent_limit] = if cloud_change_helper[:esm_to_itsm]
        if cloud_change_helper[:agent_limit] > params[:plan_quantity]
          @resync = true
          cloud_change_helper[:agent_limit]
        else
          params[:plan_quantity]
        end
      else
        sprout_check || check_agent_limit
      end
    end

    def sprout_check
      return unless sprout_plan?
      if params[:plan_quantity] > Subscription::AGENTS_FOR_FREE_PLAN
        @resync = true
        db_count_sprout_maximum_cap
      else
        (params[:plan_quantity] >= db_agents) ? params[:plan_quantity] : db_count_sprout_maximum_cap
      end
    end

    def db_count_sprout_maximum_cap # We will always get the minimum cap b/w db and free agents(3). Because sprout will always have limit of <= 3 agents. Model validation for reference: itildesk/app/models/subscription.rb: validates_numericality_of :agent_limit
      (db_agents > Subscription::AGENTS_FOR_FREE_PLAN) ? Subscription::AGENTS_FOR_FREE_PLAN : db_agents
    end

    def sprout_plan?
      @sprout_plan ||= params[:plan_id].match?(/sprout/)
    end

    def check_agent_limit
      if db_agents > params[:plan_quantity]
        @resync = true
        db_agents
      else
        params[:plan_quantity]
      end
    end

    def db_agents
      @db_agents ||= @subscription.account.full_time_agents.count
    end

    def response
      {
        result: @subscription_attributes,
        resync: @resync
      }
    end
  end
end

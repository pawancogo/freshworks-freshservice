# frozen_string_literal: true

module PrivilegeModificationConcern
    extend ActiveSupport::Concern

    included do
      AGENT_MANAGEMENT_PRIVILEGES = {
        itsm_agent_availability: [
          :request_for_absence_for_someone_else,
          :manage_agent_workschedule
        ],
        route_iq: [
          :manage_agent_load
        ],
        skill_based_routing: [
          :manage_agent_skills
        ]
      }.freeze

      # Configuration structure for privilege modifications
      PRIVILEGE_MODIFICATIONS = {
        manage_agents: {
          redis_flag: Redis::RedisKeys::MODIFY_IRP_AGENT_MANAGEMENT_PRIVILEGES,
          dependent_privileges: AGENT_MANAGEMENT_PRIVILEGES
        }
      }.freeze
    end

    private

    def handle_privilege_modifications
      return unless privileges_changed?

      PRIVILEGE_MODIFICATIONS.each do |privilege, config|
        next unless modify_privilege?(config[:redis_flag])

        new_privileges = PRIVILEGES_BY_NAME.select { |priv| has_ability?(priv, privileges.to_i) }
        old_privileges = PRIVILEGES_BY_NAME.select { |priv| has_ability?(priv, privileges_was.to_i) }

        if privilege_added?(privilege, old_privileges, new_privileges)
          add_dependent_privileges(new_privileges, config[:dependent_privileges])
        elsif privilege_removed?(privilege, old_privileges, new_privileges)
          remove_dependent_privileges(new_privileges, config[:dependent_privileges])
        end

        self.privileges = Role.privileges_mask(new_privileges)
      end
    end

    def privilege_added?(privilege, old_privileges, new_privileges)
      new_privileges.include?(privilege)
    end

    def privilege_removed?(privilege, old_privileges, new_privileges)
      !new_privileges.include?(privilege) && old_privileges.include?(privilege)
    end

    def add_dependent_privileges(privileges, dependent_privileges_config)
      dependent_privileges_config.each do |feature_flag, privilege_group|
        privileges.concat(privilege_group) unless feature_flag_enabled?(feature_flag)
      end
    end

    def remove_dependent_privileges(privileges, dependent_privileges_config)
      dependent_privileges_config.each do |_feature_flag, privilege_group|
        privileges.reject! { |p| privilege_group.include?(p) }
      end
    end

    def feature_flag_enabled?(feature_flag)
      case feature_flag
      when :itsm_agent_availability
        Account.current&.itsm_agent_availability?
      when :route_iq
        Account.current&.route_iq_enabled?
      when :skill_based_routing
        Account.current&.skill_based_routing_enabled?
      end
    end

    def modify_privilege?(redis_flag)
      $redis_others.get(redis_flag)
    end
end

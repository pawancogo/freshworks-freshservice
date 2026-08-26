# frozen_string_literal: true
module Users
  module Acl
    module ModelHelper
      include Authority::FreshdeskRails::ModelHelpers

      def exclude_unaccessible_privileges(privileges, user = self)
        accessible_privileges(privileges)
      end

      def abilities
        workspace_privileges.reduce([]) { |abilities, wp| abilities | wp.abilities }
      end

      def scoped_abilities
        scoped_abilities = {}
        workspace_privileges.each do |workspace_privilege|
          scoped_abilities[workspace_privilege.workspace_id] = {}
          User::SCOPE_MAPPING_KEY_BY_TOKEN.each { |scope, key| scoped_abilities[workspace_privilege.workspace_id][scope] = PRIVILEGES_BY_NAME.select { |privilege| has_access?(workspace_privilege.privileges_adv[key], privilege) } }
        end
        scoped_abilities
      end

      def accessible_privileges(privileges, workspace = Workspace.current)
        if business_team_addon_agent?
          allowed_priv = mask_privileges(business_agent_privileges(workspace))
        elsif workspace&.business_workspace?
          allowed_priv = mask_privileges(Helpdesk::Roles::BUSINESS_WORKSPACE_PRIVILEGES)
        else
          return privileges
        end

        return privileges & allowed_priv
      end

      # Checks if current user has the given privilege, with provided object and options.
      # Also handles utilising correct privilege during privilege splitup tasks.
      # Doesn't handles if old privilege is also present after splitup.
      # ignore_if_splitup_disabled in options - To handle newly introduced checks using new privileges introduced in
      # splitup. Helps for backward compatibility, if the splitup flag is not enabled.
      def privilege?(privilege, object = nil, options: {})
        privilege_to_validate = privilege
        if splitted_privilege?(privilege)
          return true if options[:ignore_if_splitup_disabled] && !privilege_splitup_flag_enabled?(privilege)

          privilege_to_validate = privilege_before_splitup(privilege) unless privilege_splitup_flag_enabled?(privilege)
        end

        validator = Users::Acl::UserAclValidator.new({
          user: self,
          privilege: privilege_to_validate,
          object: object,
          account_level_access: options[:account_level_access],
          restricted_leader_access: options[:restricted_leader_access],
          check_for_any_workspace: options[:check_for_any_workspace],
          workspace_id: options[:workspace_id]
        })
        has_priv = validator.user_has_privilege? || Authority::Extensible::IAM.allow?(privilege_to_validate, object, self) || false
        has_priv && validate_privilege_deprecation(privilege)
      end

      private

      # @param [Symbol] privilege
      # @return [Symbol] privilege
      # If the given privilege is part of splitup, returns the privilege based on the flag(given/corresponding
      # old privilege). Otherwise returns the given privilege.
      # Doesn't handles if old privilege is also present after splitup.
      def resolve_splitted_privilege(privilege)
        return privilege unless splitted_privilege?(privilege)

        privilege_splitup_flag_enabled?(privilege) ? privilege : privilege_before_splitup(privilege)
      end

      # @return [Boolean] true if the given privilege is part of new privileges of splitup, false otherwise
      def splitted_privilege?(privilege)
        Itil::RolesConstants::SPLITTED_PRIVILEGES_MAPPING.key?(privilege)
      end

      # @param [Symbol] privilege - new privilege that's part of splitup
      # @return [Boolean] true if the splitup flag for a given new privilege is enabled, false otherwise
      def privilege_splitup_flag_enabled?(privilege)
        Account.current.send("#{privilege_splitup_flag(privilege)}?")
      end

      # @return [Symbol] flag name for a given privilege's splitup
      def privilege_splitup_flag(privilege)
        Itil::RolesConstants::SPLITTED_PRIVILEGES_MAPPING[privilege][:flag]
      end

      # @return [Symbol] old privilege - source privilege from which given privilege is splitted
      def privilege_before_splitup(splitted_privilege)
        Itil::RolesConstants::SPLITTED_PRIVILEGES_MAPPING[splitted_privilege][:old_privilege]
      end

      # @return - none
      # Post ERM flag enablement of privileges splitup, tracks usages of old privilege, Raises error in development environment,
      # logs in other environments
      def validate_privilege_deprecation(privilege)
        is_permitted = true
        return is_permitted unless Itil::RolesConstants::PRIVILEGE_SPLIT_UP_MAPPING.key?(privilege)

        flag = Itil::RolesConstants::PRIVILEGE_SPLIT_UP_MAPPING[privilege][:flag]
        return is_permitted unless Account.current.send("#{flag}?")

        is_permitted = false if Rails.env.development?
        Rails.logger.info("Deprecated privilege usage. Use corresponding new privileges from Itil::RolesConstants::PRIVILEGE_SPLIT_UP_MAPPING. priv: #{privilege} flag: #{flag} caller: #{caller(1, 3).join("\n")}. ")
        is_permitted
      rescue StandardError => e
        Rails.logger.info("Error while handling validate_privilege_deprecation: #{e.message}")
        true
      end

      def business_agent_privileges(workspace)
        non_business_ws = workspace&.it_like_template?
        non_business_ws ? ba_access : BUSINESS_AGENT_PRIVILEGES_BY_NAME
      end

      def ba_access

          (Helpdesk::Roles::BUSINESS_AGENT_IT_WS_PRIVILEGES - Helpdesk::Roles::UNACCESSIBLE_IT_WS_PRIVS_FOR_BUSINESS_AGENT_NEW)
      end

      # rubocop:disable Cop/CopDisableFinder, Naming/PredicateName
      def has_ability?(privilege, priv_mask)
        # since the privilege helpdesk_actions is going to be there for all helpdesk agents, so the
        # helpdesk_actions privilege has not been introduced in privileges.yml/roles creation to avoid migrations.
        return agent? if privilege.eql?(:helpdesk_actions)
        super
      end
      # rubocop:enable Cop/CopDisableFinder, Naming/PredicateName

      def workspace_level_access?(privilege, scope, object, options = {})
        restricted_lvl_access = true
        access_method = "#{scope}_access?"
        user_privileges = workspace_privileges_from_cache
        workspace_id = object.workspace_id || options[:workspace_id]
        # is_a?(User) not needed here as we are passing restricted leader access as false only checks restricted workspace level access
        restricted_lvl_access = restricted_workspace_access?(workspace_id, user_privileges, false) if workspace_id.in?(account.restricted_workspace_ids_from_cache)
        workspace_level_priv = user_privileges.dig(workspace_id, :privileges_adv)
        restricted_lvl_access && (workspace_level_priv.present? && send(access_method, workspace_level_priv, privilege, object))
      end

      def restricted_workspace_access?(workspace_id, all_privileged_workspaces, restricted_leader_access)
        # This case is handled for restricted workspaces and where leader check is present and user who is part of restricted workspace
        present_in_restricted_workspace = all_privileged_workspaces.include?(workspace_id)
        return present_in_restricted_workspace unless restricted_leader_access
        present_in_restricted_workspace && workspace_privileges.where(workspace_id: workspace_id).first.try(:leader)
      end
    end
  end
end

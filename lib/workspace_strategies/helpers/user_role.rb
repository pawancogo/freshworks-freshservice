# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module UserRole
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[default_workspace_id allowed_workspaces privileges validate_workspace_ids transform_role_workspace_params].freeze
      end

      def msp_default_workspace_id
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def itsm_default_workspace_id
        ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      end

      def msp_allowed_workspaces(workspace_id:)
        (workspace_id == ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? ::Account.current.workspaces_from_cache_by_display_ids.keys : Array(workspace_id)
      end

      def itsm_allowed_workspaces(workspace_id:)
        Array(workspace_id)
      end

      def msp_privileges(user_privileges:, workspace_id:)
        if Account.current.msp_client_acl?
          if workspace_id == ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            user_privileges.dig(workspace_id, :privileges_adv)
          else
            privileges_adv = user_privileges.dig(workspace_id, :privileges_adv)
            global_privileges_adv = user_privileges.dig(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, :privileges_adv)
            return global_privileges_adv if privileges_adv.blank?

            privileges_adv.map { |scope, value| [scope, (value.to_i | global_privileges_adv[scope].to_i).to_s] }.to_h
          end
        else
          user_privileges.dig(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, :privileges_adv)
        end
      end

      def itsm_privileges(user_privileges:, workspace_id:)
        user_privileges.dig(workspace_id, :privileges_adv)
      end

      def msp_validate_workspace_ids(workspace_ids:)
        valid_workspace_ids = Account.current.msp_client_acl? ? Account.current.workspaces.where('state != ? AND display_id in (?)', ::Workspace::ARCHIVED_STATE, workspace_ids).pluck(:display_id) : Array(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        invalid_workspace_ids = workspace_ids - valid_workspace_ids
        { success:  invalid_workspace_ids.blank? }.tap do |validity|
          unless validity[:success]
            validity[:message] = 'flash.agents.msp_role_in_non_global_ws'
            validity[:options] = {}
          end
        end
      end

      def itsm_validate_workspace_ids(workspace_ids:)
        valid_workspace_ids = ::Account.current.workspaces.where('state != ? AND display_id in (?)', ::Workspace::ARCHIVED_STATE, workspace_ids).pluck(:display_id)
        invalid_workspace_ids = workspace_ids - valid_workspace_ids
        { success:  invalid_workspace_ids.blank? }.tap do |validity|
          unless validity[:success]
            validity[:message] = 'flash.agents.workspaces_not_present'
            validity[:options] = { workspace_ids: invalid_workspace_ids }
          end
        end
      end

      def msp_transform_role_workspace_params(role:, role_type:)
        if Account.current.msp_client_acl?
          if role[:workspace_ids].present? && role[:workspace_id].nil?
            role[:workspace_ids] = role[:workspace_ids].uniq
            role[:workspace_id] = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          else
            role[:workspace_ids] = [role[:workspace_id]]
            role[:workspace_id] = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          end
        else
          role[:workspace_id] = ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if role[:workspace_id].nil?
        end
      end

      def itsm_transform_role_workspace_params(role:, role_type:)
        default_workspace_id = (role_type == Role::ROLE_TYPES[:admin]) ? ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID : ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
        if Account.current.msp_client_acl?
          if role[:workspace_id].nil? && role[:workspace_ids].nil?
            role[:workspace_id] = default_workspace_id
            role[:workspace_ids] = [role[:workspace_id]]
          elsif role[:workspace_id].nil?
            role[:workspace_id] = role[:workspace_ids].first
          else
            role[:workspace_ids] = [role[:workspace_id]]
          end
        else
          role[:workspace_id] = default_workspace_id if role[:workspace_id].nil?
        end
      end
    end
  end
end

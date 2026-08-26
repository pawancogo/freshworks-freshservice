# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Solution
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base

      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[scoper category_permitted_params article_filter_fields folders_permissible_fields api_workspace_ids_field_name folder_visibility folder_managing_scope agent_folder_visibility_scope customer_folder_visibility_scope accessible_in_portal? category_position support_category_ids visible_article article_permitted_params external_article_permitted_params accessible_workspace_ids agent_workspace_access? portal_ids].freeze
      end

      def itsm_category_position(category, current_portal)
        category.portal_solution_categories.detect { |psc| psc.portal_id == current_portal&.id }&.position
      end

      def msp_category_position(category, _current_portal)
        category.position
      end

      # Returns the category ids for the current portal for ITSM account
      # This is used to list related articles in support portal.
      # @param [Portal] current_portal
      # @return [Array] Category ids
      def itsm_support_category_ids(current_portal)
        current_portal.accessible_portal_solution_categories.map(&:solution_category_id)
      end

      # Returns the category ids for the current account as we don't have portal-category mapping for MSP account
      # This is used to list related articles in support portal.
      # @param [Portal] _current_portal
      # @return [Array] Category ids
      def msp_support_category_ids(_current_portal)
        Account.current.solution_categories.ids
      end

      def msp_scoper(_current_portal)
        Account.current
      end

      def itsm_scoper(current_portal)
        current_portal
      end

      def msp_article_filter_fields
        @msp_article_filter_fields ||= (::Solution::Constants::FILTER_BY_FIELDS + ::Solution::Constants::MSP_ADDITIONAL_FILTER_BY_FIELDS).freeze
      end

      def itsm_article_filter_fields
        ::Solution::Constants::FILTER_BY_FIELDS
      end

      def msp_category_permitted_params
        @msp_category_permitted_params ||= (::Solution::Constants::CATEGORY_PERMITTED_FIELDS - [:workspace_id]).freeze
      end

      def itsm_category_permitted_params
        ::Solution::Constants::CATEGORY_PERMITTED_FIELDS
      end

      def msp_article_permitted_params
        @msp_article_permitted_params ||= (::Solution::Constants::ARTICLE_FIELDS - %w[workspace_id]).freeze
      end

      def itsm_article_permitted_params
        ::Solution::Constants::ARTICLE_FIELDS
      end

      def msp_external_article_permitted_params
        @msp_external_article_permitted_params ||= (::Solution::Constants::EXTERNAL_ARTICLE_FIELDS - %w[workspace_id]).freeze
      end

      def itsm_external_article_permitted_params
        ::Solution::Constants::EXTERNAL_ARTICLE_FIELDS
      end

      def itsm_folder_visibility
        @itsm_folder_visibility ||= ::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN.values
      end

      def msp_folder_visibility
        @msp_folder_visibility ||= ::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN.except(:departments, :workspaces).values
      end

      def itsm_api_workspace_ids_field_name
        :workspace_ids
      end

      def msp_api_workspace_ids_field_name
        :applicable_to_workspace_ids
      end

      def msp_folders_permissible_fields
        @msp_folders_permissible_fields ||= (::Solution::Constants::FOLDERS_PERMITTED_FIELDS - [:department_ids, :workspace_ids, :workspace_id, :portal_access_mode, :portal_ids]).freeze
      end

      def itsm_folders_permissible_fields
        base_fields = ::Solution::Constants::FOLDERS_PERMITTED_FIELDS - [:applicable_to_workspace_ids]
        base_fields -= [:portal_access_mode, :portal_ids] unless Account.current.esm_multiple_portals_itsm?
        base_fields.freeze
      end

      def itsm_agent_folder_visibility_scope(scope, agent_workspace_visibility_scope, agents_in_workspace_visibility_scope, _client_applicability_scope, agent_groups_visibility_scope)
        scope = scope.and(agent_workspace_visibility_scope)
        scope
          .or(agents_in_workspace_visibility_scope)
          .or(agent_groups_visibility_scope)
      end

      def msp_agent_folder_visibility_scope(scope, _agent_workspace_visibility_scope, _agents_in_workspace_visibility_scope, client_applicability_scope, agent_groups_visibility_scope)
        scope
          .and(client_applicability_scope)
          .or(agent_groups_visibility_scope)
      end

      def itsm_customer_folder_visibility_scope(requester_scope, _client_applicability_scope, requester_groups_visibility_scope, department_visibility_scope)
        scope = requester_scope
          .or(department_visibility_scope)
          .or(requester_groups_visibility_scope)
        scope.from_accessible_workspaces
      end

      def msp_customer_folder_visibility_scope(requester_scope, client_applicability_scope, requester_groups_visibility_scope, _department_visibility_scope)
        requester_scope
          .and(client_applicability_scope)
          .or(requester_groups_visibility_scope)
      end

      def itsm_folder_managing_scope(group_access_scopes, no_access_scopes, _client_access_scopes, _no_group_access_scopes)
        group_access_scopes.or(no_access_scopes).where(ancestry: nil).ids
      end

      def msp_folder_managing_scope(group_access_scopes, _no_access_scopes, client_access_scopes, _no_group_access_scopes)
        client_access_scopes.and(group_access_scopes).where(ancestry: nil).ids
      end

      def itsm_accessible_in_portal?(current_portal, category_id)
        return current_portal.accessible_solution_categories.from_portal_workspaces.where(id: category_id).exists? if
          ::Account.current.multiple_portals_itsm_enabled?

        current_portal.main_portal || current_portal.has_solution_category?(category_id)
      end

      def msp_accessible_in_portal?(_current_portal, _category_id)
        true
      end
      def itsm_visible_article(article_id, parent_ws_id)
        ::User.current.visible_articles.find_by(id: article_id, workspace_id: [parent_ws_id, ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
      end

      def msp_visible_article(article_id, parent_ws_id)
        @item = ::User.current.visible_articles.find_by(id: article_id)
        return @item if @item && @item.applicable_to_workspace_ids.any? { |id| [parent_ws_id, ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID].include?(id) }
        nil
      end

      def itsm_accessible_workspace_ids
        ::Workspace.fetch_accessible_workspace_ids
      end

      def msp_accessible_workspace_ids
        ::Workspace.fetch_accessible_workspace_ids(true)
      end

      def itsm_portal_ids(folder)
        return ::Solution::Constants::ALL_PORTALS_VISIBILITY_IDENTIFIER if folder.nil?

        if folder.root.specific_portals_access?
          folder.root.portal_accesses.pluck(:portal_id)
        else
          ::Solution::Constants::ALL_PORTALS_VISIBILITY_IDENTIFIER
        end
      end

      def msp_portal_ids(_folder)
        nil
      end

      # Determines if an agent has workspace-based access to a folder
      # For MSP: agent has access if any of agent's workspace display_ids are in folder.applicable_to_workspace_ids
      # For ITSM: agent has access if agent's workspaces include the folder's workspace_id
      # @param user [User]
      # @param folder [::Solution::Folder]
      # @return [Boolean]
      def itsm_agent_workspace_access?(user, folder)
        ws_ids = user.workspaces.map(&:display_id)
        ws_ids.include?(folder.workspace_id)
      end

      def msp_agent_workspace_access?(user, folder)
        applicable_ids = folder.applicable_to_workspace_ids
        ws_ids = (user.user_workspaces(CommonConstants::VIEW_PRIVILEGE_MAPPING[:solution]) - [::Workspace.global_workspace]).map(&:display_id)
        applicable_ids.all? { |applicable_id| ws_ids.include?(applicable_id) }
      end
    end
  end
end

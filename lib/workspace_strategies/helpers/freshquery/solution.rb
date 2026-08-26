# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Freshquery
      module Solution
        extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
        extend self

        private

        def allowed_keys
          @allowed_keys ||= [:ws_query, :support_suggest_ws_query, :support_spotlight_ws_query, :related_articles_ws_query].freeze
        end

        # Constructs freshquery for searching articles in agent portal for MSP account
        # @param [Hash] es_params
        # @param [Integer] ws_id
        # @return [String]
        def msp_ws_query(es_params, ws_id)
          applicable_to_workspace_ids_query = Search::Fql::GenericQuery.new(
            key: 'applicable_to_workspace_ids',
            values: applicable_to_workspace_ids(ws_id),
            all_ids: Account.current.workspaces_from_cache.map(&:display_id)
          ).build_condition
          es_params[:freshquery].present? ? "#{es_params[:freshquery]} AND #{applicable_to_workspace_ids_query}" : applicable_to_workspace_ids_query
        end

        # Constructs freshquery for searching articles in agent portal for ITSM account
        # @param [Hash] es_params
        # @param [Integer] ws_id
        # @return [String]
        def itsm_ws_query(es_params, ws_id)
          workspace_ids = [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, ws_id] if ws_id.present?
          workspace_ids ||= (!::User.current.can_manage_solutions?) ? ::Workspace.fetch_accessible_workspace_ids(true) : []
          workspace_query = ::Workspace.exclude_archived_workspace_query(workspace_ids)
          es_params[:freshquery].present? ? "#{es_params[:freshquery]} AND #{workspace_query}" : workspace_query
        end

        # Constructs freshquery for searching articles in support portal using spotlight search for MSP account
        # @param [String] freshquery
        # @param [Integer] _ws_id
        # @return [String]
        def msp_support_spotlight_ws_query(freshquery, _ws_id)
          "#{freshquery} AND applicable_to_workspace_ids: #{applicable_to_workspace_ids.join(',')}"
        end

        # Constructs freshquery for searching articles in support portal using spotlight search for ITSM account
        # @param [String] freshquery
        # @param [Integer] ws_id
        # @return [String]
        def itsm_support_spotlight_ws_query(freshquery, ws_id)
          return freshquery if ws_id.blank?

          workspace_ids = [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, ws_id]
          workspace_query = "workspace_id:#{workspace_ids.join(',')}"
          freshquery_result = "#{freshquery} AND #{workspace_query}"
          Search::Fql.with_non_arch_ws_cond(freshquery_result)
        end

        # Constructs freshquery for searching articles in support portal using suggest search for MSP account
        # @param [String] freshquery
        # @return [String]
        def msp_support_suggest_ws_query(freshquery)
          Search::Fql.new('applicable_to_workspace_ids', applicable_to_workspace_ids).parenthesize.f_and(Search::Fql.create_from_query(freshquery)).to_s
        end

        # Constructs freshquery for searching articles in support portal using suggest search for ITSM account
        # @param [String] freshquery
        # @return [String]
        def itsm_support_suggest_ws_query(freshquery)
          Search::Fql.with_non_arch_ws_cond(freshquery, restrict_to_portal: ::Account.current.esm_multiple_portals_itsm?)
        end

        def itsm_related_articles_ws_query
          return if ::User.current.workspace_ids.blank? || !::User.current.agent?
          ids = ::Workspace.where(display_id: ::User.current.workspace_ids).where.not(state: ::Workspace::WORKSPACE_STATE[:archived]).reorder(nil).order(:display_id).pluck(:display_id)
          return if ids.blank?
          "OR ( #{"folder_visibility:#{::Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:workspaces]}"} AND ( #{Search::Utils.build_freshquery({"group_folder_workspace_ids": ids})} ) )"
        end

        def msp_related_articles_ws_query
          "AND (applicable_to_workspace_ids: #{applicable_to_workspace_ids.join(',')})"
        end

        # Determines the applicable workspace IDs for the current user.
        #
        # When user is not logged in, we return the global workspace ID as folder visibility `all users` cannot be set
        # when folder visibility is specific clients. This makes sure that we return articles that are applicable
        # to only all clients. When user is logged in, we check if the user is an agent or a member.
        # If the user is an agent, we fetch the accessible workspace IDs for the agent including the global workspace.
        # If the user is a contact, we fetch the member workspace IDs and add the global workspace ID as we need to show
        # articles that are applicable to all clients along with the clients that the contact is a member of.
        #
        # Having this as a method to determine the applicable workspace IDs allows for overriding if required.
        # @return [Array<Integer>] A list of workspace IDs applicable to the current user.
        def applicable_to_workspace_ids(ws_id = nil)
          return [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, ws_id] if ws_id
          return [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] unless ::User.current

          if ::User.current.agent?
            if Account.current.msp_client_acl?
              user_ws = ::User.current.privileged_workspaces_cache(CommonConstants::VIEW_PRIVILEGE_MAPPING[:solution])
              user_ws << ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
            else
              ::Workspace.fetch_accessible_workspace_ids(true)
            end
          else
            ::User.current.member_workspace_ids << ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          end
        end
      end
    end
  end
end

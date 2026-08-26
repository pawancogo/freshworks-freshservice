# frozen_string_literal: true
module Asset
  module Services
    class AssetFieldChoices
      def initialize(choice)
        @choice = choice
      end

      def call
        begin
          safe_send(@choice)
        rescue => e
          Rails.logger.error "Error while fetching choices #{e.message} : #{e.backtrace}"
          nil
        end
      end

      private

      def asset_types
        Account.current.ci_types.find_from_cache(:all).map { |type| [type.id, type.label] }
      end

      def asset_impacts
        Cmdb::ConfigItem.business_impact_list.sort
      end

      def workspace_agents
        Workspace.bound_identifier.agents_from_cache.collect { |au| [au.user_id, au.user.name] }
      end

      def wf_locations
        Cmdb::Location.get_locations(Account.current).paginate(page: 1, per_page: 2500)
      end

      def department_list
        Itil::Department.get_departments.collect { |dept| [dept[0], dept[1]] }
      end

      def groups
        Account.current.groups_from_cache.map { |g| [g.id, g.name] }
      end

      def wf_groups
        Workspace.bound_identifier.groups_from_cache.collect { |grp| [grp.id, CGI.unescapeHTML(grp.name)] }
      end

      def workspace_choices
        Account.current.workspaces_from_cache.where(
          display_id: fetch_workspace_ids).collect { |ws| [ws.display_id, ws.name] }
      end

      def fetch_workspace_ids # refer to fetch_workspace_ids method in lib/va/wf_automation_definition.rb
        ws_ids = (Account.current.workspaces_from_cache.visible.pluck(:display_id) - (User.current&.unaccessible_workspace_ids_to_user || []))
        CommonConstants::ITIL_MODULES.include?(:asset) ? (ws_ids & Workspace.non_business_ws_ids) : ws_ids
      end

      def date_options
        Cmdb::CmdbHelper::CREATED_WITHIN_VALUES.map { |opt| [opt[2], I18n.t(opt[1]) ] }
      end

      def expiry_range_values
        Cmdb::CmdbHelper::EXPIRY_RANGE_VALUES.map { |opt| [opt[2], I18n.t(opt[1]) ] }
      end

      def discovery_enabled_options
        [ [ true, I18n.t('enabled')], [ false, I18n.t('disabled')] ]
      end

      def locations
        Account.current.cmdb_locations.each_slice(10_000).flat_map { |batch| batch.map { |l| [l.id, l.name] } }
      end

      def all_agents
        Account.current.all_agents_from_cache.collect { |p| [p.user.id, p.user.deactivated_name] }
      end

      %w(asset_authors asset_sources).each do |meth_name|
        define_method(meth_name) do
          sources = []
          Cmdb::CmdbHelper.const_get("#{meth_name.upcase}_BY_NAME").each do |source_name, value|
            sources << [source_name, I18n.t("cmdb.items.filters.#{value}_label")]
          end
          sources.sort_by(&:last)
        end
      end

      def created_by_sources
        asset_authors.reject { |authors| authors[0] == Cmdb::CmdbHelper::WORKFLOW_AUTHOR }
      end

      def last_updated_by_sources
        asset_authors
      end

      def usage_types
        Cmdb::CmdbHelper::USAGE_TYPE.map { |t| [t[2], I18n.t(t[0])] }
      end

      def wf_asset_sources
        sources = []
        Cmdb::ConfigItemSource.all.each do |source|
          sources << [source.id, I18n.t("cmdb.items.filters.#{Cmdb::CmdbHelper::ASSET_SOURCES_BY_NAME[source.value]}_label")]
        end
        sources.sort_by(&:last)
      end

      def none
        [''.freeze, I18n.t('none')]
      end

      def any
        ['--'.freeze, I18n.t('any_val.any') ]
      end

      def any_group
        ['--'.freeze, I18n.t('any_val.any_group')]
      end
    end
  end
end

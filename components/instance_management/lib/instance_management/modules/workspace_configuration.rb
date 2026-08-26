# frozen_string_literal: true

module InstanceManagement
  module Modules
    class WorkspaceConfiguration < InstanceManagement::Core::Configuration
      def scoper
        WorkspaceService::Manager.get_service.scoper.all_workspaces.order(display_id: :asc).includes(%i[workspace_logo leaders])
      end

      def export(model)
        WorkspaceBlueprint.render_as_hash(model, view: :config_export)
      end

      def import(workspace, api_name, model_hash, import_options = {})
        workspace ||= scoper.new(api_name: api_name)
        logo_attributes = workspace_logo_attributes(model_hash)
        leaders = model_hash.delete(:leaders)
        workspace.assign_attributes(model_hash)
        workspace.cloned_workspace = true
        workspace.skip_workspace_created_email = true
        set_workspace_logo_attributes(workspace, logo_attributes)
        workspace.save!
        handle_restricted_workspace(workspace, leaders)
        import_result(:completed, workspace)
      end

      def post_item_import
        Account.current.clear_workspaces_from_cache
        DataVersion::Account.set(account_id: Account.current.id, entity: 'Workspace')
        return unless Workspace.current.global_workspace? && BaseRedis.get_key("ESM_WORKSPACE::#{Account.current.id}") != 'true'
        BaseRedis.set_key_and_expiry("ESM_WORKSPACE::#{Account.current.id}", true)
      end

      private

      def workspace_logo_attributes(model_hash)
        workspace_logo = model_hash.delete(:workspace_logo)
        return if workspace_logo.blank?

        {
          description: :workspace_logo,
          content_remote_url: workspace_logo[:content_path],
          content_content_type: workspace_logo[:content_content_type],
          content_file_size: workspace_logo[:content_file_size],
          content_file_name: workspace_logo[:content_file_name]
        }
      end

      def set_workspace_logo_attributes(model, logo_attributes)
        return if logo_attributes.blank?
        begin
          model.workspace_logo_attributes = logo_attributes
        rescue => e
          ::Utils::TaggedLogger.info("message = #{e.message}", 'SetWorkspaceLogo')
          ::Utils::TaggedLogger.info("backtrace = #{e.backtrace}", 'SetWorkspaceLogo')
        end
      end

      def handle_restricted_workspace(workspace, leaders)
        return if leaders.blank?

        template_type = Workspace::TEMPLATE_TYPE[:it] if workspace.it_like_template?
        user_ids = leaders.map { |api_name| resolve(:UserConfiguration, api_name, save_partially_completed: true) }
        workspace.add_agent(user_ids, true, template_type, true)
      end
    end
  end
end

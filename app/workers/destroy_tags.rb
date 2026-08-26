# frozen_string_literal: true
class DestroyTags < BaseWorker
  sidekiq_options queue: :destroy_tags

  def perform(args)
    begin
      RequestStore.store[:bulk_tag_update] = true
      @args = args
      return unless WorkspaceStrategies::Visible.new(module_type: :tags, workspace: workspace).call

      # MSP TODO: Need to refactor this
      if account.itsm?
        delete_workspace_tags
      else
        delete_account_tags
      end
    ensure
      RequestStore.store[:bulk_tag_update] = false
    end
  end

  private

  attr_reader :args

  def delete_workspace_tags
    tags = workspace.tags.where(id: args[:tag_ids])
    workspace_cond = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, args[:workspace_id]]

    tags.each do |item|
      begin
        other_tag_uses_workspaces = item.workspace_ids - workspace_cond
        if other_tag_uses_workspaces.present?
          tag_uses = item.tag_uses.where(workspace_id: workspace_cond)
          deleted_taguses_count = tag_uses.size
          tag_uses.destroy_all
          item.update(tag_uses_count: (item.tag_uses_count - deleted_taguses_count))
        else
          item.destroy
        end
        workspace.clear_tags_from_cache
      rescue => e
        NewRelic::Agent.notice_error(e)
      end
    end
  end

  def delete_account_tags
    tags = account.tags.includes(:tag_uses).where(id: args[:tag_ids])
    tags.destroy_all
    account.clear_tags_from_cache
  end

  def account
    @account ||= Account.current
  end

  def workspace
    @workspace ||= Workspace.find_by(display_id: args[:workspace_id]).make_current
  end
end

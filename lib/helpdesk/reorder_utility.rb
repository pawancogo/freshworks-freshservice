module Helpdesk::ReorderUtility
  include ::InstanceManagementConcerns::SandboxConcern
  REORDER_SUPPORTED_MOD = ['Workflow::WfBase', 'Helpdesk::SlaPolicy', 'BusinessCalendar', 'Helpdesk::OlaPolicy']
  DIFF_SUPPORTED_MOD = ['Workflow::WfBase']

  def reorder(is_respond_to = true)
    new_pos = ActiveSupport::JSON.decode params[:reorderlist]
    items_modified = []
    reorder_scoper.each do |reorder_item|
      new_p = new_pos[reorder_item.id.to_s]
      if new_p.present? && reorder_item.position != new_p
        items_modified << reorder_item
        reorder_item.update_columns(position: new_p)
        update_sb_data(reorder_item) if Account.current.v2_prod? && reorder_item.class.name.in?(DIFF_SUPPORTED_MOD)
      end
    end
    enqueue_reverse_sync
    clear_reorder_cache(items_modified)
    return unless is_respond_to
      respond_to do |format|
        format.html { redirect_to reorder_redirect_url }
        format.js { head :ok }
      end
  end

  def global_reorder
    reorder_categories(reorder_scoper, params[:reorderlist])
    respond_to do |format|
      format.html { redirect_to reorder_redirect_url }
      format.js { head :ok }
    end
  end

  # This method is used to maintain the consistency on the order of position in UI and Backend.
  # Used in SLA Policy and workflows
  def compare_and_reorder
    new_pos = ActiveSupport::JSON.decode params[:reorderlist]
    old_pos = ActiveSupport::JSON.decode params[:initialItemsPosition]
    reorder_array = params[:reorderedItems].split(',')
    items_modified = []
    reorder_scoper.each do |reorder_item|
      new_p = new_pos[reorder_item.id.to_s]
      old_p = old_pos[reorder_item.id.to_s]
      if reorder_item.position != new_p
        reorder_item.position = new_p
        if reorder_array.include?(reorder_item.id.to_s) && old_p != new_p
          reorder_item.frontend_positions = [old_p, new_p]
          items_modified << reorder_item
          reorder_item.save
        else
          items_modified << reorder_item
          reorder_item.save if new_p.present?
        end
        update_sb_data(reorder_item) if Account.current.v2_prod? && reorder_item.class.name.in?(DIFF_SUPPORTED_MOD)
      end
    end
    enqueue_reverse_sync
    clear_reorder_cache(items_modified)
    respond_to do |format|
      format.html { redirect_to reorder_redirect_url }
      format.js { head 200 }
    end
  end

  private
  def clear_reorder_cache(items)
    # no-op. override in classes which require a cache clear
  end

  def update_sb_data(reorder_item)
    return unless sb_exist?
    klass_name = Account.current.sandbox_v3? ? reorder_item.class.name : reorder_item.class.name.underscore
    klass_id = reorder_item.id
    workspace_id = reorder_item.workspace_id
    create_sb_data(klass_name, klass_id, :modified, workspace_id) if fetch_mapper_data(klass_id, klass_name, workspace_id).blank?
  end

  def enqueue_reverse_sync
    return unless valid_reverse_sync?
    record = reorder_scoper.first
    klass_name = record.class.name
    return unless REORDER_SUPPORTED_MOD.include?(klass_name)
    position_config = RS_MODEL_CONFIG.dig(klass_name, :position_config)
    query_hsh = position_config.dig(:reorder_scope).each_with_object({}) do |attribute, hsh|
      hsh[attribute] = record.read_attribute(attribute)
    end
    args = {
      table_name: klass_name,
      module_name: klass_name,
      user_id: User.current.id,
      reorder_scope: query_hsh
    }
    SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, args)
  end

  def valid_reverse_sync?
    Workspace.multi_workspace_mode? && Workspace.current.global_workspace? && Account.current.has_sandbox?
  end

  def reorder_categories(categories, reorderlist)
    new_pos = ActiveSupport::JSON.decode reorderlist
    items_modified = []
    categories.each do |reorder_item|
      new_p = new_pos[reorder_item.id.to_s]
      if reorder_item.global_position != new_p
        items_modified << reorder_item
        reorder_item.global_position = new_p
        # We have already used sneaky_save in the reorder method, it's not scoping account_id in query. So, refactored the query to have account_id in query
        # Ideally, this is not the premanent solution, we will come up with a better solution in future.
        # Example query :
        # previous query using sneaky_save :
        # UPDATE `catalog_categories` SET `catalog_categories`.`global_position` = 12 WHERE `catalog_categories`.`id` = 2
        # new query with update_all:
        # UPDATE `catalog_categories` SET `catalog_categories`.`global_position` = 12 WHERE `catalog_categories`.`id` = 2 AND `catalog_categories`.`account_id` = 1755084893

        reorder_item.class.unscoped
                    .where(id: reorder_item.id, account_id: reorder_item.account_id)
                    .update_all(global_position: new_p)
      end
    end
    clear_reorder_cache(items_modified)
    categories
  end
end
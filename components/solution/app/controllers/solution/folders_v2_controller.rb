# frozen_string_literal: true

class Solution::FoldersV2Controller < Solution::ApplicationController
  include ReorderUtilityConcern
  include Solution::EntitiesCounts
  include Solution::SoftDeleteFilter
  include Solution::DeleteRestoreConcern

  skip_before_action :load_object, :after_load_object, only: [:reorder, :autocomplete, :meta]

  around_replica_for(actions: %i[show index])
  before_action :load_category, only: :reorder

  def index
    render_data(folders_json)
  end

  def meta

    render_data(build_folders_meta_result, status: :ok)
  end

  def show
    render_view(Solution::FolderBlueprint, @item, 200, view: private_show_view, root: :folder, root_folder: @item.root)
  end

  def create
    if @item.save
      render_view(Solution::FolderBlueprint, @item.reload, 201, view: private_show_view, root: :folder, root_folder: @item.root)
    else
      render_errors(@item.errors)
    end
  end

  def parent_path
    render_view(Solution::FolderBlueprint, ancestry, 200, view: :parent_path, root: :folders)
  end

  def sub_folders
    render_view(Solution::FolderBlueprint, ancestry, 200, view: :descendants)
  end

  def update
    super
    return if performed?
    render_view(Solution::FolderBlueprint, @item.reload, 200, view: private_show_view, root: :folder)
  end

  def autocomplete
    results = []
    if params[:q].present?
      conditions = ["solution_folders.name LIKE ?", "%#{params[:q]}%"]
      if params[:category_id]
        load_category
        return if performed?
      end
      folders = Solution::Folder.all_visible_and_managing_folders(@category || current_account)
      folders = folders.from_non_archived_workspaces
      results = folders.where(conditions).includes({group_folder: [:group_accesses, :requester_group_accesses, :department_accesses], managing_group_folder: :group_accesses})
      associate_workspace = params[:associate_workspace].eql?('true')
    end
    return render_view(Solution::FolderBlueprint, results, 200, {view: :autocomplete, root: :folders, associate_workspace: associate_workspace })
  end

  private

  def folders_json
    Solution::FolderBlueprint.render_as_json(folders, view: private_index_view, root: :folders, meta: folder_index_meta, article_counts: article_counts_for_folders, subfolder_counts: subfolder_counts_for_folders)
  end

  def folders
    @_folders ||= paginate_items(local_scoper)
  end

  def article_counts_for_folders
    return {} unless private_api?
    article_counts(folders.map(&:id))
  end

  def subfolder_counts_for_folders
    return {} unless private_api?
    subfolder_counts(folders.map(&:id))
  end

  def ancestry
    folder.path
  end

  def folder
    @_folder ||= begin
      scope = Solution::Folder.all_visible_and_managing_folders(current_account)
      scope = scope.with_deleted if current_account.er_solution_soft_delete?
      scope.find_by(id: params[:id])
    end
  end

  def local_scoper
    @local_scoper ||= begin
      scoper = parent_id ? parent.children : current_account.folders.where(ancestry: nil)
      scoper = scoper.all_visible_and_managing_folders(category || current_account).includes(folder_includes)
      if Solution::SoftDeleteFilter.trash_view?(params)
        scoper = Solution::Folder.include_deleted_descendants(scoper.with_deleted, only_deleted: true) if params[:category_id].blank?
        scoper = scoper.from_non_archived_workspaces.only_deleted
      end
      apply_trash_sort(scoper)
    end
  end

  def category
    @_category ||= begin
      scope = category_scoper
      scope = scope.with_deleted if Solution::SoftDeleteFilter.trash_view?(params)
      scope.find_by(id: params[:category_id])
    end
  end

  def parent_id
    current_account.solution_folder_hierarchy_allowed? ? params[:parent_id].presence : nil
  end

  def folder_includes
    [:category, { group_folder: group_folder_includes }, managing_group_folder: :group_accesses]
  end

  def group_folder_includes
    [:group_accesses, :requester_group_accesses, :department_accesses, :workspace_accesses]
  end

  def folder_index_meta
    { count: local_scoper.size, page: params[:page], per_page: params[:per_page] }
  end

  def scoper
    current_obj = (@category || current_account).folders
    current_obj = current_obj.with_deleted if actions_load_deleted_item? && current_account.er_solution_soft_delete?
    current_obj.from_non_archived_workspaces.includes(:category)
  end

  def actions_load_deleted_item?
    [:show, :permanent_delete, :restore].include?(params[:action].to_sym)
  end

  def private_show_view
    private_api? ? :private_api_show : :public_api
  end

  def private_index_view
    private_api? ? :private_api : :public_api
  end

  def load_category
    @category = category_scoper.find_by(id: params[:category_id])
    render_errors({ category_id: "can't be blank" }) unless @category
  end

  def category_scoper
    WorkspaceStrategies::Helpers::Solution.fetch(:scoper, current_portal).solution_categories
  end

  def reorder_scoper
    @category.folders.where(id: params[:reorderlist].keys)
  end

  def validate_params
    params[cname].delete(:approval_settings) unless Account.current.features_included?(:solution_approvals)
    params[cname][:applicable_to_workspace_ids] = @item.applicable_to_workspace_ids if !params[cname].key?(:applicable_to_workspace_ids) && @item&.applicable_to_workspace_ids.present?
    params[cname][:folder_visibility] = @item&.visibility
    folder = Solution::FolderValidation.new(params[cname])
    render_custom_errors(folder, true) unless folder.valid?(action_name.to_sym)
  end

  def parent
    current_account.folders.find(parent_id)
  end

  def sanitize_params
    params[cname].delete(:folder_visibility)
    assign_value_for_nested_attributes if validate_visibility(params[cname][:visibility])
    assign_value_for_managing_attributes if params[cname].key?(:manage_by_group_ids)
    validate_group_folder
    @item.preserve_removed_groups(params[cname]) if params['action'].eql?('update') && @item
  end

  def accessible_permit_keys
    WorkspaceStrategies::Helpers::Solution.fetch(:folders_permissible_fields)
  end

  def validate_group_folder
    return if params[:category_id] && load_category
    args = {}
    visibility = params[cname][:visibility]
    if (group_folder_attributes = params[cname][:group_folder_attributes])
      if visibility.eql?(Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:groups])
        args[:group_ids] = group_folder_attributes[:group_ids]
      elsif visibility.eql?(Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:departments])
        args[:department_ids] = group_folder_attributes[:department_ids]
      elsif visibility.eql?(Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:requester_groups])
        args[:requester_group_ids] = group_folder_attributes[:requester_group_ids]
      elsif visibility.eql?(Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:workspaces])
       args[:workspace_ids] = group_folder_attributes[:workspace_ids]
      end
    end
    args[:action] = params[:action]
    args[:parent_id] = params[cname][:parent_id]
    args[:folder_type] = @item&.is_default?
    args[:category_type] = @category&.is_default?
    args[:approval_settings] = params[cname][:approval_settings]
    args[:visibility] = visibility
    args[:managing_group_folder_attributes] = params.dig(cname, :managing_group_folder_attributes)
    if (managing_group_folder_attributes = params[cname][:managing_group_folder_attributes])
      args[:manage_by_group_ids] = managing_group_folder_attributes[:group_ids]
    end
    args[:workspace_ids] = params[cname][:applicable_to_workspace_ids] if params[cname][:applicable_to_workspace_ids]
    args.merge!(params[cname].slice(:portal_access_mode, :portal_ids).to_h.symbolize_keys.merge(category: @category)) if Account.current.esm_multiple_portals_itsm?
    folder_delegator = Solution::FolderDelegator.new(args, @item)
    render_custom_errors(folder_delegator, true) and return unless folder_delegator.valid?
  end

  def validate_filter_params(additional_fields = [])
    params.permit(:category_id, :version, :format, :k, :per_page, :page, :parent_id, :filter, :dir, :sort_by)
    folder_filter = Solution::FoldersFilterValidation.new(params, nil, true)
    render_errors(folder_filter.errors, folder_filter.error_options) unless folder_filter.valid?
  end

  def assign_value_for_nested_attributes
    params[cname][:group_folder_attributes] = { department_ids: nil, group_ids: nil, requester_group_ids: nil, workspace_ids: nil }
    if params[cname].key?(:department_ids)
      params[cname][:group_folder_attributes][:department_ids] = params[cname].delete(:department_ids).uniq
      params[cname][:group_folder_attributes][:access_type] = Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:departments]
    elsif params[cname].key?(:group_ids)
      params[cname][:group_folder_attributes][:group_ids] = params[cname].delete(:group_ids).uniq
      params[cname][:group_folder_attributes][:access_type] = Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:groups]
    elsif params[cname].key?(:requester_group_ids)
      params[cname][:group_folder_attributes][:requester_group_ids] = params[cname].delete(:requester_group_ids).uniq
      params[cname][:group_folder_attributes][:access_type] = Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:requester_groups]
    elsif params[cname].key?(:workspace_ids)
      params[cname][:group_folder_attributes][:workspace_ids] = params[cname].delete(:workspace_ids).uniq
      params[cname][:group_folder_attributes][:access_type] = Helpdesk::Access::ACCESS_TYPES_KEYS_BY_TOKEN[:workspaces]
    end
    # In case of folder update
    if @item && @item.group_folder
      params[cname][:group_folder_attributes][:id] = @item.group_folder.id
    end
  end

  def assign_value_for_managing_attributes
    params[cname][:managing_group_folder_attributes] = {}
    group_ids = params[cname].delete(:manage_by_group_ids)
    unless group_ids.blank?
      params[cname][:managing_group_folder_attributes][:group_ids] = group_ids.uniq
    else
      params[cname][:managing_group_folder_attributes] = { _destroy: true }
    end
    # In case of folder update
    if @item && @item.managing_group_folder
      params[cname][:managing_group_folder_attributes][:id] = @item.managing_group_folder.id
    end
  end

  def after_load_object
    render_request_error(:folder_access_denied, 403, user_id: current_user.id, folder_id: @item.id) unless @item && (@item.is_managed_by?(current_user) || @item.visible?(current_user))
  end

  def permit_fields
    [:category_id, reorderlist: {}]
  end

  def clear_reorder_cache(objects)
    current_account.incr_portal_cache_version
  end

  def validate_visibility(visibility)
    return Solution::Constants::VISIBILITY_KEYS_BY_TOKEN.fetch_values(:departments, :requester_groups, :workspaces, :groups).include?(visibility)
  end

  def build_folders_meta_result
    folder_scope = apply_deleted_filter(current_account.folders)
    article_scope = apply_deleted_filter(current_account.solution_articles)

    if params[:folder_id].present?
      folder = current_account.folders.with_deleted.find(params[:folder_id])
      all_descendant_folder_ids = folder.descendants.with_deleted.ids
      return { count: { folders: 0, articles: article_scope.where(folder_id: folder.id).count } } if all_descendant_folder_ids.none?

      folder_scope  = folder_scope.where(id: all_descendant_folder_ids)
      article_scope = article_scope.where(folder_id: [folder.id] + all_descendant_folder_ids)
    elsif params[:category_id].present?
      category = current_account.solution_categories.with_deleted.find(params[:category_id])
      folders = Solution::Folder.with_deleted.where(category_id: category.id)
      return { count: { folders: 0, articles: 0 } } if folders.none?

      folder_scope = folder_scope.where(id: folders)
      article_scope = article_scope.where(folder_id: folders)
    end

    { count: { folders: folder_scope.count, articles: article_scope.where(language: params[:language]).count } }
  end
end

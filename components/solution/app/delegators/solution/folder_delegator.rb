# frozen_string_literal: true
class Solution::FolderDelegator < BaseDelegator
  validate :validate_departments
  validate :validate_groups
  validate :validate_requester_groups
  validate :validate_manage_by_groups
  validate :is_default_category
  validate :is_default_folder
  validate :validate_approval_settings
  validate :validate_workspace_ids
  validate :validate_parent_id, if: -> { %w(create update).include?(@action) }
  validate :folder_max_allowed_depth, if: -> { %w(create update).include?(@action) && @parent_id.present? }
  validate :parent_cannot_be_self, if: -> { %w(update).include?(@action) }
  validate :parent_cant_be_descendant, if: -> { %w(update).include?(@action) }
  validate :validate_moving_tree_depth, if: -> { @parent_id.present? && %w(update).include?(@action) }
  validate_for_account :validate_visibility_workspace_mapping, mode: :msp, if: :validate_visibility_workspace_mapping?
  validate :validate_portal_ids_present_for_specific_mode, if: -> { Account.current.esm_multiple_portals_itsm? }
  validate :validate_portal_ids_exist_for_account, if: -> { Account.current.esm_multiple_portals_itsm? }
  validate :validate_portal_ids_applicable_to_workspace, if: -> { Account.current.esm_multiple_portals_itsm? }

  def initialize(params, obj)
    @params = params
    @departments_ids = params[:department_ids] || []
    @group_ids = params[:group_ids] || []
    @requester_group_ids = params[:requester_group_ids] || []
    @manage_by_group_ids = params[:manage_by_group_ids] || []
    @category_type = params[:category_type]
    @folder_type = params[:folder_type]
    @action = params[:action]
    @folder = obj
    @parent_id = params[:parent_id]
    @portal_access_mode = params[:portal_access_mode]
    @workspace_ids = params[:workspace_ids] || []
    @portal_ids = params[:portal_ids] || []
    @category = params[:category]
  end

  def validate_parent_id
    errors.add(:ancestry, I18n.t("solution.folders.invalid_parent_folder_id")) if @parent_id && !Account.current.folders.exists?(id: @parent_id)
  end

  def validate_moving_tree_depth
    return if new_tree_height <= Solution::Folder.max_hierarchy_depth - 1
    errors.add(:parent_id, I18n.t("solution.folders.folder_hierarchy_depth", max_depth: Solution::Folder.max_hierarchy_depth ))
  end

  def new_tree_height
    # Returns the result tree height after update
    parent&.depth.to_i + tree_height
  end

  def parent_cannot_be_self
    errors.add(:parent_id, I18n.t("solution.folders.parent_id_and_id_validation")) if @parent_id.to_i == @folder.id
  end

  def folder_max_allowed_depth
    errors.add(:parent_id, I18n.t("solution.folders.folder_hierarchy_depth", max_depth: Solution::Folder.max_hierarchy_depth )) unless parent_depth_below_limit?
  end

  def parent_cant_be_descendant
    errors.add(:parent_id, I18n.t("solution.folders.parent_id_and_id_validation")) if parent&.descendant_of?(@folder)
  end

  def validate_departments
    if @departments_ids.present?
      invalid_ids = @departments_ids - Account.current.departments.where(id: @departments_ids).pluck(:id)
      errors.add(:department_ids, I18n.t("solution.error_msg.invalid_ids", name: :department, ids: invalid_ids)) if invalid_ids.present?
    end
  end

  def validate_groups
    if @group_ids.present?
      invalid_ids = @group_ids - Account.current.groups_from_cache.map(&:id)
      errors.add(:group_ids, I18n.t("solution.error_msg.invalid_ids", name: :group, ids: invalid_ids)) if invalid_ids.present?
    end
  end

  def validate_manage_by_groups
    if @manage_by_group_ids.present?
      invalid_ids = @manage_by_group_ids - Account.current.groups_from_cache.map(&:id)
      errors.add(:manage_by_group_ids, I18n.t("solution.error_msg.invalid_ids", name: "manage by group", ids: invalid_ids)) if invalid_ids.present?
    end
  end

  def validate_requester_groups
    if @requester_group_ids.present?
      invalid_ids = @requester_group_ids - Account.current.requester_groups.where(id: @requester_group_ids).pluck(:id)
      errors.add(:requester_group_ids, I18n.t("solution.error_msg.invalid_ids", name: "requester group", ids: invalid_ids)) if invalid_ids.present?
    end
  end

  def validate_workspace_ids
    return if @workspace_ids.blank?
    invalid_ids = @workspace_ids - Account.current.workspaces_from_cache_by_display_ids.keys
    field_name = WorkspaceStrategies::Helpers::Solution.fetch(:api_workspace_ids_field_name)
    errors.add(field_name, I18n.t("solution.error_msg.invalid_ids", name: "Workspaces", ids: invalid_ids)) if invalid_ids.present?
  end

  def is_default_category
    errors.add(:category_id, I18n.t("solution.folders.default_category")) if @category_type
  end

  def is_default_folder
    errors.add(:folder_id, I18n.t("solution.folders.default_folder")) if @folder_type
  end

  def validate_approval_settings
    return if Solution::SolutionFolderApproverValidator.new(params: @params, folder: @folder).valid?
    @errors.add(:approval_settings, I18n.t('solution.folders.invalid_approver_ids'))
  end

  private

  def parent_depth_below_limit?
    # zero based indexing that's why we are doing 'Solution::Folder.max_hierarchy_depth - 1'
    parent&.depth.to_i + 1 <= Solution::Folder.max_hierarchy_depth
  end

  def parent
    @_parent ||= Account.current.folders.find_by(id: @parent_id)
  end

  def tree_height
    @folder.subtree.select(&:childless?).map(&:depth).max - @folder.depth
  end

  def validate_visibility_workspace_mapping
    errors.add(:visibility, I18n.t('solutions.errors.invalid_visibility')) if ((@params[:visibility] || @folder.visibility) == Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:anyone]) && !@workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  def validate_visibility_workspace_mapping?
    @workspace_ids.present? && @action == 'update' && errors[:visibility].blank?
  end

  def portal_access_mode_specific?
    modes = Solution::Folder.portal_access_modes
    modes[@portal_access_mode] == modes[:specific]
  end

  def specific_mode_portals_present?
    portal_access_mode_specific? && @portal_ids.present?
  end

  def validate_portal_ids_present_for_specific_mode
    return unless portal_access_mode_specific?
    return if @portal_ids.present?
    errors.add(:portal_ids, I18n.t("solution.folders.portal_ids_required_for_specific_mode"))
  end

  def validate_portal_ids_exist_for_account
    return unless specific_mode_portals_present?
    invalid_ids = @portal_ids - Account.current.portals.where(id: @portal_ids).ids
    return if invalid_ids.empty?

    errors.add(:portal_ids, I18n.t("solution.error_msg.invalid_ids", name: "Portal", ids: invalid_ids))
  end

  def should_validate_portal_ids?
    (specific_mode_portals_present?) ||
      (@portal_ids.blank? && @portal_access_mode.blank? && @folder&.portal_access_mode_specific?)
  end

  def validate_portal_ids_applicable_to_workspace
    return unless should_validate_portal_ids?
    invalid_ids = (@portal_ids || @folder&.root&.portal_accesses&.pluck(:portal_id)) - applicable_portal_ids_for_folder
    return if invalid_ids.empty?
    errors.add(:portal_ids, I18n.t('solutions.errors.portals_not_applicable_to_workspace', portal_ids: invalid_ids.join(', ')))
  end

  def applicable_portal_ids_for_folder
    category = @category.presence || @folder.category
    category_workspace_id = category&.workspace_id
    return [] if category_workspace_id.nil?
    Account.current.workspaces_from_cache_by_display_ids[category_workspace_id]&.portal_ids_with_global_mapping || []
  end
end

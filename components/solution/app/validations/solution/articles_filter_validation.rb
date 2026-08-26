# frozen_string_literal: true

class Solution::ArticlesFilterValidation < FilterValidation
  attr_accessor :folder_id, :category_id, :status, :user_id, :ids, :dir, :sort_by, :filter, :included_workspaces, :excluded_workspaces, :destination_folder_id

  validates :folder_id, :category_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }, on: :index
  validates :status, custom_inclusion: { in: Solution::Article::STATUS_NAMES_BY_KEY.keys, ignore_string: :allow_string_param }, on: :index
  validates :dir, custom_inclusion: { in: Solution::Constants::SORT_BY_DIRECTIONS, ignore_string: :allow_string_param }, on: :index
  validates :sort_by, custom_inclusion: { in: Solution::Constants::SORT_BY_FIELDS, ignore_string: :allow_string_param }, on: :index
  validate :validate_filter, if: :filter, on: :index
  validates_for_account :included_workspaces, :excluded_workspaces, data_type: { rules: String, allow_nil: false }, on: :index, mode: :msp
  validate_for_account :validate_workspace, if: -> { included_workspaces || excluded_workspaces }, on: :index, mode: :msp

  validates :ids, required: true, on: [:bulk_update_user_id, :bulk_delete, :bulk_update_status, :bulk_update_folder_id, :clone]
  validates :ids, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0} }, on: [:bulk_update_user_id, :bulk_update_status, :bulk_update_folder_id, :clone]

  validates :user_id, required: true, custom_numericality: { only_integer: true, greater_than: 0 }, on: :bulk_update_user_id
  validates :status, required: true, custom_inclusion: { in: Solution::Article::STATUS_NAMES_BY_KEY.keys }, on: :bulk_update_status
  validates :folder_id, required: true, custom_numericality: { only_integer: true, greater_than: 0 }, on: :bulk_update_folder_id
  validates :destination_folder_id, required: true, custom_numericality: { only_integer: true, greater_than: 0 }, on: :clone

  validates :folder_id, absence: true, on: [:bulk_update_user_id, :bulk_delete]
  validates :user_id, absence: true, on: [:bulk_update_status, :bulk_update_folder_id, :bulk_delete]
  validates :status, absence: true, on: [:bulk_update_user_id, :bulk_update_folder_id, :bulk_delete]
  validates :category_id, absence: true, on: [:bulk_update_user_id, :bulk_update_status, :bulk_update_folder_id, :bulk_delete]
  validates :folder_id, required: true, on: [:bulk_update_status], if: -> { draft_article? }

  validate :validate_destination_folder_access, on: :clone

  private

  def draft_article?
    Solution::Article.where(id: ids, folder_id: Solution::Folder.drafts_folder&.id).present?
  end

  def validate_filter
    errors.add(:filter, message: :not_included, list: WorkspaceStrategies::Helpers::Solution.fetch(:article_filter_fields).join(',')) unless WorkspaceStrategies::Helpers::Solution.fetch(:article_filter_fields).include?(filter)
  end

  def validate_workspace
    return if errors[:included_workspaces].present? || errors[:excluded_workspaces].present?
    workspace_ids = included_workspaces || excluded_workspaces
    workspace_ids = workspace_ids.split(',').map(&:to_i)
    errors.add(:workspace, message: :global_workspace_not_allowed) if workspace_ids.present? && workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    return unless workspace_ids

    valid_workspace_ids = Account.current.workspaces.where('state != ? AND display_id in (?)', Workspace::ARCHIVED_STATE, workspace_ids).pluck(:display_id)

    invalid_workspace_ids = workspace_ids - valid_workspace_ids

    errors.add(:workspace, message: :workspaces_not_present, workspace_ids: invalid_workspace_ids) if invalid_workspace_ids.present?
  end

  def validate_destination_folder_access
    return if destination_folder && user_can_publish_to_destination_folder?
    errors.add(:destination_folder_id, :access_denied)
  end

  def destination_folder
    @_destination_folder ||= Solution::Folder.find_by(id: destination_folder_id)
  end

  def user_can_publish_to_destination_folder?
    return true if User.current.agent.all_solutions_permission(:publish_solution)
    managing_folder_ids = Solution::Folder.all_managing_folders(Account.current, :publish_solution).ids
    workspace_ids = User.current.user_workspace_ids(:publish_solution)
    managing_folder_ids.include?(destination_folder.id) && workspace_ids.include?(destination_folder.workspace_id)
  end
end

# frozen_string_literal: true
class AnnouncementsFilterValidation < FilterValidation
  attr_accessor :state, :include, :include_array, :workspace_id

  validates :state, data_type: { rules: String }, custom_inclusion: { in: Itil::Announcement::FILTERS }
  validates :include, data_type: { rules: String }
  validates :workspace_id, custom_numericality: { only_integer: true, allow_nil: true, ignore_string: :allow_string_param }, if: -> { workspace_id.present? }
  validate_for_account :validate_workspace_id, if: -> { workspace_id.present? }, mode: :itsm
  validate :validate_include, if: -> { errors[:include].blank? && include }

  def validate_workspace_id
    ws_ids = Account.current.workspaces.visible.collect(&:display_id)
    if workspace_id.to_i > Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      errors.add(:workspace_id, I18n.t(:'flash.agents.user_not_mapped_to_workspace')) unless ws_ids.include?(workspace_id.to_i)
    elsif workspace_id.to_i == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      errors.add(:workspace_id, I18n.t(:'flash.agents.global_ws_id'))
    else
      errors.add(:workspace_id, I18n.t(:'flash.agents.user_not_mapped_to_workspace')) if ws_ids.empty?
    end
  end

  def validate_include
    valid_includes = WorkspaceStrategies::Helpers::Announcement.fetch('valid_includes')
    @include_array = include.split(',').map!(&:strip)
    invalid_includes = (@include_array - valid_includes) if @include_array.present?
    return unless invalid_includes.present?
    errors.add(:include, :not_included, list: valid_includes.join(', '))
  end
end

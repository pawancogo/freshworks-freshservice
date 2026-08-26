# frozen_string_literal: true
class Helpdesk::ApiLeaderboardValidation < FilterValidation
  include Helpdesk::ApiLeaderboardConstants

  attr_accessor :id, :category, :date_range, :workspace_id

  validates :id, required: true, data_type: { rules: String }, on: :group_agents
  validates :category, required: true, data_type: { rules: String }
  validates :date_range, required: true, data_type: { rules: String }
  validates :workspace_id, required: true, custom_inclusion: { in: proc { Account.current.workspaces_from_cache_by_display_ids.keys - [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }, ignore_string: :allow_string_param, detect_type: true  }

  validate :valid_id?, if: -> { id && errors[:id].blank? }
  validate :valid_category?, if: -> { category && errors[:category].blank? }
  validate :valid_date_range?, if: -> { date_range && errors[:date_range].blank? }

  def valid_id?
    group = Account.current.groups_from_cache.detect { |x| x.id.eql?(id.to_i) }
    errors.add(:id, I18n.t('cmdb.contract.invalid_group_id')) if group.nil?
  end

  def valid_category?
    errors.add(:category, I18n.t('validation.invalid_category')) unless CATEGORIES.include?(category) && valid_love_category?
  end

  def valid_date_range?
    errors.add(:date_range, I18n.t('validation.invalid_date_range')) unless RANGE_IN_MONTHS_AGO.key?(date_range)
  end

  def valid_love_category?
    return true unless category.eql?(LOVE_CATEGORY)
    # Agents/Groups can get points under Love Category through customer satisfaction surveys for which Surveys feature should be enabled.
    Account.current.features_included?(:surveys)
  end
end

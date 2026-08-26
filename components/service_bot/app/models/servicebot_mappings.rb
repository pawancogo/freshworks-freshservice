# frozen_string_literal: true
class ServicebotMappings < ApplicationRecord
  belongs_to_account
  belongs_to :group, foreign_key: :mappable_id, inverse_of: :servicebot_mappings
  validates :mappable_id, :external_group_id, :channel, presence: true
  validates :channel, inclusion: { in: %w(slack msteams) }
  enum channel: { slack: 1, msteams: 2 }

  scope :order_by_id, -> { order('id DESC') }

  def additional_settings
    (self[:additional_settings] || {}).with_indifferent_access
  end

  def additional_settings=(new_settings = {})
    new_settings = additional_settings.deep_merge(new_settings)
    super(new_settings)
  end
end

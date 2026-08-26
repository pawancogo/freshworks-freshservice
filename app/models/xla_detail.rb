# frozen_string_literal: true

class XlaDetail < ApplicationRecord
  self.table_name = 'xla_details'
  self.primary_key = 'id'

  include ::XlaConstants

  attribute :meta, :json, default: {}

  belongs_to_account
  belongs_to :xla_entity, polymorphic: true

  before_validation :set_default_scores_and_levels, on: :create

  def meta
    return {} if self[:meta].blank?
    meta_data = self[:meta].is_a?(String) ? JSON.parse(self[:meta]) : self[:meta]
    meta_data.with_indifferent_access
  end

  private

  def set_default_scores_and_levels
    XLA_SCORE_KEYS.each do |col|
      self[col] = SCORE_DEFAULT if self[col].nil?
    end

    XLA_SCORE_LEVEL_KEYS.each do |col|
      self[col] = SCORE_LEVEL_DEFAULT if self[col].nil?
    end
  end
end

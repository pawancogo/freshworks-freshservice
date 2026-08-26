# frozen_string_literal: true

class ServicebotThread < ApplicationRecord
  belongs_to_account
  belongs_to :user, class_name: 'User', foreign_key: 'user_id'
  belongs_to :threadable, polymorphic: true
  validates :user_id, :threadable_type, :channel, :thread_id, :threadable_id, presence: true
  validates :channel, inclusion: { in: %w(slack msteams gchat) }
  validates :scope, inclusion: { in: %w(dm_scope group_scope) }
  enum channel: { slack: 1, msteams: 2, gchat: 3 }
  enum scope: { dm_scope: 1, group_scope: 2 }

  scope :auto_ticket, -> { where("JSON_EXTRACT(meta, '$.auto_ticket') = true") }
  scope :non_auto_ticket, -> { where("JSON_EXTRACT(meta, '$.auto_ticket') IS NULL OR JSON_EXTRACT(meta, '$.auto_ticket') = false") }
end

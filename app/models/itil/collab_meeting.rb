# frozen_string_literal: true
# encoding: utf-8
class Itil::CollabMeeting < ApplicationRecord
  self.table_name =  'itil_collab_meetings'
  self.primary_key = :id

  xss_sanitize only: [:context_type]

  belongs_to_account

  belongs_to :context, polymorphic: true, inverse_of: :meeting
  belongs_to :user, class_name: 'User', foreign_key: :created_by, inverse_of: false

  enum channel: { ms_teams: 0, slack: 1 }
end

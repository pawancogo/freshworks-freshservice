# frozen_string_literal: true

class PortalAccess < ApplicationRecord
  self.table_name = 'portal_accesses'
  self.primary_key = :id

  include ::UtilityConcerns::CentralService

  belongs_to_account
  belongs_to :portal, class_name: 'Portal'
  belongs_to :visible, polymorphic: true

  VISIBLE_TYPES = {
    folder: 'Solution::Folder'
  }.freeze

  validates :portal_id, :visible_type, presence: true
  validates :visible_type, inclusion: { in: VISIBLE_TYPES.values }, allow_blank: false

  central_publishable central_target: :portal_access, blueprint: PortalAccessBlueprint
end

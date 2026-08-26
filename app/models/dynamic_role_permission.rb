# frozen_string_literal: false
class DynamicRolePermission < ApplicationRecord
  self.table_name = 'dynamic_role_permissions'
  self.primary_key = :id

  belongs_to_account
  belongs_to :role
  belongs_to :resource, polymorphic: true
end

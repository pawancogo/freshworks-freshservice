# frozen_string_literal: true

class PartnerMigration < ApplicationRecord
  self.primary_key = :id

  belongs_to_account

  self.table_name = 'partner_migrations'
end

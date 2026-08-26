class EsEnabledAccount < ApplicationRecord
  self.primary_key = :id

  belongs_to_account
  validates_presence_of :account_id

end

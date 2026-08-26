class OutgoingEmailDomainCategory < ApplicationRecord
  belongs_to_account

  validates_uniqueness_of :email_domain, scope: :account_id

  scope :active, -> { where(enabled: true) }
end

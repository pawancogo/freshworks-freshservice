# frozen_string_literal: true
class Cmdb::ContractRenewalItem < ApplicationRecord

  include Contract::ContractConstants

  self.table_name = 'cmdb_contract_renewal_items'
  self.primary_key = :id

  xss_sanitize only: [:name, :comments], plain_sanitizer: [:name, :comments]
  # These validations can be moved to API validators when we provide api v2 for contracts]
  validates_length_of :name, maximum: 255, allow_blank: true
  validates_presence_of :cost
  validates_numericality_of :cost, greater_than_or_equal_to: 0, less_than_or_equal_to: Cmdb::CmdbConstants::MAX_COST_VAL - 0.01
  validates_numericality_of :item_count, allow_nil: true, only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: Cmdb::CmdbConstants::MAX_INT_VAL - 1

  belongs_to_account

  belongs_to :renewal, class_name: 'Cmdb::ContractRenewal'

  def as_json(options = {})
    options[:methods] = (options[:methods] || []).push(:_destroy) if marked_for_destruction?
    options[:except] = [:account_id, :renewal_id, :allocation_type]
    super(options)['contract_renewal_item']
  end
end

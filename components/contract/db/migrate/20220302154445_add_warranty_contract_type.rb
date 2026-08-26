# frozen_string_literal: true
class AddWarrantyContractType < ActiveRecord::Migration[5.2]
  shard :all

  def self.up
    AccountIterator.each(select: [:id, :name], joins: [:features], conditions: ['features.type = ?', 'CmdbFeature']) do |account|
      warranty_type = account.cmdb_contract_types.new(name: 'Warranty', description: '', approval_required: 0)
      warranty_type.is_default = 1
      warranty_type.contract_type_id = 4
      warranty_type.save
      Rails.logger.info("Warranty Contract Type Added for account - #{account.id}")
    end
  end
end

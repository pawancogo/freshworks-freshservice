class Cmdb::ContractItem < ApplicationRecord

  include Itil::SaveModelChanges
  include Workspace::NonArchivedScope
  include ::UtilityConcerns::CentralService
  # include FsRabbitMq::Publisher
  self.table_name = "cmdb_contract_items"
  self.primary_key = :id

  concerned_with :contract_item_custom_reports
  include ::Cmdb::ContractItem::ContractItemCustomReports

	belongs_to_account
	belongs_to :contract, class_name: "Cmdb::Contract", inverse_of: :contract_items
	belongs_to :item, class_name: "Cmdb::ConfigItem"
  before_validation :set_added_on, on: :create
  central_publishable central_target: :contract_item, blueprint: Contract::ContractItemBlueprint

  D42_ITEM_TYPES = {
    asset: 2,
    device: 3,
    resource: 4
  }.freeze

  ARCHIVED_ITEM_TYPE = {
    archived_device: 5,
    archived_resource: 6
  }.freeze

  ITEM_TYPE = {
    default: 1, # default is used for freshservice assets
  }.merge(D42_ITEM_TYPES)
  
  private

  def push_to_central_v2?
    return false if archived_item_type?
    super
  end

  def archived_item_type?
    ARCHIVED_ITEM_TYPE.values.include?(item_type)
  end

  def set_added_on
    now =  Time.zone.now
    start_date = self.contract.try(:current_data).start_date
    end_date = self.contract.try(:current_data).end_date
    
    if start_date && ((!end_date && start_date > now) || (end_date && !now.between?(start_date,end_date)))
      added_on = start_date
    else
      added_on = now.to_date
    end
    self.added_on = added_on
  end
end
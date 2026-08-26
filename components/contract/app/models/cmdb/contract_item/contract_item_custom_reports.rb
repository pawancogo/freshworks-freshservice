# File not use in SLM Phase 1, Retaining for Phase 2
class Cmdb::ContractItem
  module ContractItemCustomReports
    extend ActiveSupport::Concern

    included do
      attr_accessor :rmq_contract_details, :rmq_contract_identifiers, :rmq_contract_basic_properties
    end

    def to_rmq_json(keys=nil)
      return contract_item_identifiers if (@model_changes.present? and @model_changes[:deleted])
      rmq_contract_item_details ||= [contract_item_identifiers, contract_item_basic_properties].reduce(&:merge)
    end

    private

    def contract_item_identifiers
      rmq_contract_identifiers ||= {
        "contract_item_id"  =>  id,
        "account_id"        =>  account_id,
        "contract_id"   =>  contract_id,
        "item_id"       =>  item_id,
        "deleted"       =>  (@model_changes.present? and @model_changes[:deleted]) ? 1 : 0
      }
    end

    def contract_item_basic_properties
      rmq_contract_item_basic_properties ||= {
        "created_at"    =>  created_at ? created_at.utc : nil,
        "ci_type_id"    =>  item.ci_type_id,
        "impact_id"     =>  item.impact,
        "department_id" =>  item.department_id,
        "location_id"   =>  item.location_id
      }
    end

    def message_for_delete
    {
        "contract_item_id" =>  id,
        "account_id"       =>  account_id
    }
    end
  end
end

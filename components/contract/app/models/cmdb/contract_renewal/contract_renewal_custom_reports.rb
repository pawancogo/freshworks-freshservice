class Cmdb::ContractRenewal
  module ContractRenewalCustomReports
    extend ActiveSupport::Concern

    included do
      attr_accessor :rmq_contract_renewal_details, :rmq_contract_renewal_identifiers,
        :rmq_contract_renewal_basic_properties, :rmq_contract_basic_properties, :associated_properties
    end

    def to_rmq_json(keys=nil)
      rmq_contract_renewal_details ||= [contract_renewal_identifiers,
                                        contract_renewal_basic_properties,
                                        contract_basic_properties].reduce(&:merge)

    end

    private

    def contract_renewal_identifiers
      rmq_contract_renewal_identifiers ||= {
        "contract_renewal_id" =>  id,
        "contract_id"  =>  contract_id,
        "account_id"  =>  account_id
      }
    end

    def contract_renewal_basic_properties
      rmq_contract_renewal_basic_properties ||= {
        "history_type_id"   =>   history_type,
        "requester_id"   =>   requester_id,
        "approver_id"    =>   approver_id,
        "license_count"  =>   license_count,
        "status"         =>   status,
        "renewal_type"   =>   renewal_type,
        "cost"           =>   cost,
        "start_date"     =>   start_date ? start_date.utc : nil,
        "end_date"       =>   end_date ? end_date.utc : nil,
        "approval_processed_at"      =>   approval_processed_at ? approval_processed_at.utc: nil,
        "deleted"        =>   (@model_changes.present? and @model_changes[:deleted]) ? 1 : 0
      }
    end

    def contract_basic_properties
      rmq_contract_basic_properties ||= {
        "product_id"     =>   contract.product_id,
        "vendor_id"      =>   contract.vendor_id,
        "contract_type"  =>   contract.contract_type,
        "license_type"   =>   contract.license_type,
        "ci_type_id"     =>   contract.product ? contract.product.ci_type_id : nil,
        "category_id"    =>   contract.product ? contract.product.category_id : nil,
        "created_at"     =>   contract.created_at.utc,
        "notify_before"  =>   contract.notify_before,
        "notify_expiry"  =>   contract.notify_expiry,
        "display_id"     =>   contract.display_id,
      }
    end

    #Jeet Not being used as of now.
    def associated_properties
      rmq_contract_renewal_associated_properties ||= {
        "in_use_license_count" => contract.contract_items.count(id),
        "available_license_count" => license_count - contract.contract_items.count(id),
        "percentage_of_license_used" => (contract.contract_items.count(id)/license_count) * 100
      }
    end
  end
end

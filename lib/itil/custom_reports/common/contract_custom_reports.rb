module Itil::CustomReports::Common::ContractCustomReports
    extend ActiveSupport::Concern

  included do
    attr_accessor :rmq_contract_details, :rmq_contract_identifiers, :rmq_contract_basic_properties
  end

  def to_rmq_json(keys=nil)
    return contract_identifiers if (@model_changes.present? and @model_changes[:deleted])
    rmq_contract_details ||= [contract_identifiers, contract_basic_properties].reduce(&:merge)

  end

  private

  def contract_identifiers
    rmq_contract_identifiers ||= {
      "contract_id" =>  id,
      "account_id"  =>  account_id,
      "display_id"  =>  display_id,
      "deleted"     =>  (@model_changes.present? and @model_changes[:deleted]) ? 1 : 0
    }
  end

  def contract_basic_properties
    rmq_contract_basic_properties ||= {
      "product_id"     =>   product_id,
      "vendor_id"      =>   vendor_id,
      "contract_type"  =>   contract_type,
      "license_type"   =>   license_type,
      "created_at"     => created_at.utc,
      "notify_before"  => notify_before,
      "notify_expiry"  => notify_expiry,
      "contract_renewal_id"   =>   current_data.id,
      "history_type_id"   =>   current_data.history_type,
      "requester_id"   =>   current_data.requester_id,
      "approver_id"    =>   current_data.approver_id,
      "license_count"  =>   current_data.license_count,
      "status"         =>   current_data.status,
      "renewal_type"   =>   current_data.renewal_type,
      "cost"           =>   current_data.cost,
      "start_date"     =>   current_data.start_date ? current_data.start_date.utc : nil,
      "end_date"       =>   current_data.end_date ? current_data.end_date.utc : nil,
      "approval_processed_at"      =>   current_data.approval_processed_at ? current_data.approval_processed_at.utc: nil,
      "ci_type_id"     =>   product ? product.ci_type_id : nil,
      "category_id"    =>   product ? product.category_id : nil
    }
  end

  def message_for_delete
    {
      "contract_id" =>  id,
      "account_id"  =>  account_id
    }
  end
end

module Itil::CustomReports::Contract::PropertiesHelper

  include Contract::ContractConstants
  include Cmdb::CmdbConstants

  def get_license_type_list
    license_types =  LICENSE_TYPE.collect{|license_type| [license_type[2],I18n.t(license_type[1])] }
    license_types.insert(0,[0, I18n.t('custom_reports.contract.filter.any')])
  end

  def get_product_list
  	ci_type = Cmdb::CiType.find_by(ref_id: CI_TYPES[:software])
    ActiveRecord::Base.execute("select id,name from itil_products where account_id = ? and ci_type_id in (?) and status != ?", Account.current.id, ci_type.subtree_ids, Itil::Product::STATUS_KEYS_BY_TOKEN[:retired]).collect{|i| i}
  end

  def get_vendor_list
    ActiveRecord::Base.execute("select id,name from itil_vendors where account_id = ?", Account.current.id).collect{|i| i}
  end


  def get_compliance_status
    Itil::CustomReports::Constants::ContractConstants::COMPLIANCE_STATUS.collect{ |compliance_status| [compliance_status[2], compliance_status[1]] }
  end

end

module Itil::CustomReports::Contract::ContractPostTransform
  private
  include Itil::CustomReports::Constants::ContractConstants

  def fetch_equivalents key,value,item_obj=nil
    case key
        when :product_id
          @product_map ? @product_map[value.to_i] : Account.current.itil_products.find_by(id: value.to_i).try(:name)
        when :vendor_id
          @vendor_map ? @vendor_map[value.to_i] : Account.current.itil_vendors.find_by(id: value.to_i).try(:name)
        when :compliance_status
          COMPLIANCE_STATUS_MAP[value.to_i]
        when :license_type
           value.eql?("0") ? I18n.t('cmdb.contract.any') : I18n.t(Contract::ContractConstants::LICENSE_TYPE_OPTIONS[value.to_i])
        else 
          return value
    end
  end

  def get_item_ids report_hash,column_name, item_ids = []
    report_hash.each {|record| item_ids << record[column_name] }
    item_ids
  end

  def fetch_compliance_color key
    key = key.downcase.gsub(" ","_").to_sym
    return Itil::CustomReports::Constants::ContractConstants::COMPLIANCE_STATUS_COLORS_BY_KEY[key]
  end 

end

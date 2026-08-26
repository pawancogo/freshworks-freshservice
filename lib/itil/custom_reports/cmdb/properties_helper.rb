module Itil::CustomReports::Cmdb::PropertiesHelper

 include Cmdb::CmdbHelper
 
  def get_custom_field_choices ci_type,field
      special_case = [["-1", I18n.t('none')]] 
      domtype = field.dom_type
      case domtype
          when "dropdown_blank"
              return field.nested_choices_with_special_case([['', I18n.t('none')]])
          when "dropdown"
              case field.field_type
                    when "custom_dropdown"
                        return special_case + field.picklist_values.collect { |c| [c.id, c.value ] }
                    when "default_product"
                        return special_case + get_product_list(ci_type)
                    when "default_vendor"
                        return special_case + get_vendor_list
                    when "default_installed_machine"
                        return special_case + get_installed_machine_list
                    when "default_domain"
                        return special_case + get_domain_list
                    when "default_asset_state"
                        return special_case + get_asset_state_list
                    when "default_aws_account"
                        return special_case + get_aws_account_list
                    when "default_aws_region" 
                        return special_case + get_aws_region_list
                    else
                        return special_case + field.picklist_values.collect{|c| [c.id,c.value]}
              end
          when "checkbox"
              return Itil::CustomReports::Constants::ReportConstants::CHECKBOX_OPTIONS.collect{|i| [i[0],I18n.t("custom_reports.checkbox.#{i[1]}")]} 
      end
  end


  #vel - try to move all these dropdown list to cache  - To be taken later
  def get_ci_types_list all_assets=false
    ci_type_options = @ci_types.collect{|ci_type| [ci_type.id,ci_type.label]}
    all_assets ?  ci_type_options.insert(0,[0, I18n.t('custom_reports.cmdb.filter.all_assets')]) : ci_type_options
  end

  def get_business_impact_list
    BUSINESS_IMPACT.map{ |i| [i[2],I18n.t(i[1])] }
  end

  def get_department_list
    ActiveRecord::Base.execute("select id,name from itil_departments where account_id = ?", Account.current.id) .collect{|item| item}
  end

  def get_location_list
     locations = Cmdb::Location.get_locations(Account.current)
     locations.delete_at(0)
     locations
  end

  def get_product_list ci_type=nil
    if ci_type.present? #Display all products in case of "All Assets"  CI Type
        ActiveRecord::Base.execute("select id,name from itil_products where account_id = ? and ci_type_id in (?) and status != ?", Account.current.id, ci_type.subtree_ids, Itil::Product::STATUS_KEYS_BY_TOKEN[:retired]).collect{|i| i}
    else
        ActiveRecord::Base.execute("select id,name from itil_products where account_id = ? and status != ?", Account.current.id, Itil::Product::STATUS_KEYS_BY_TOKEN[:retired]).collect{|i| i}
    end
  end

  def get_vendor_list 
    ActiveRecord::Base.execute("select id,name from itil_vendors where account_id = ?", Account.current.id).collect{|i| i}
  end


  #vel -  lazy load these fields
  def get_installed_machine_list #ramya - To be checked as the no of installed machine is huge in number
    Account.current.ci_types.computer.fetch_subtree_ci_items.collect{|i| [i.id,i.name]}
  end

  def get_domain_list
    ActiveRecord::Base.execute("select id,name from itil_domains where account_id = ? and domain_source = ?", Account.current.id, Itil::Domain::DOMAIN_SOURCE[:adsync]).collect{|i| i}
  end

  def get_asset_state_list
    Cmdb::CiTypeFieldValues.fetch_ci_asset_states(Account.current).map{|i| i.reverse}
  end

  def get_aws_account_list
    ActiveRecord::Base.execute("select id,name from cloud_services where account_id = ?", Account.current.id).collect{|i| i}
  end

  def get_aws_region_list
    Itil::AwsConstants::REGION_NAMES_BY_ID.to_a
  end

  def get_contract_list
    ActiveRecord::Base.execute("select id,name from cmdb_contracts where account_id = ?", Account.current.id).collect{|i| i}
  end

  def get_product_acq_mode_list
    [['-1', I18n.t('none')]].concat(Itil::Product::MODE_OPTIONS.map(&:reverse))
  end

  def get_author_type_list
    Itil::CustomReports::Constants::CmdbConstants::AUTHOR_TYPE.collect{|i| [i[0],I18n.t("custom_reports.cmdb.author_type.#{i[2]}")]}
  end

end
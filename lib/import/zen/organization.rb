module Import::Zen::Organization

 class CompanyProp < Import::FdSax
   element :name
   element :id , :as => :import_id
 end

 def save_organization company_xml
  department_prop = Import::Zen::Organization::CompanyProp.parse(company_xml)
  BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,'total_departments')
  department = @current_account.departments.find_by(name: department_prop.name)
  unless department
      department = @current_account.departments.create(:name => department_prop.name)
      BaseRedis::SpamWatcher.incr_value_of_hash_key(Import::Constants.import_status_hash,'completed_departments')
  end
end

end
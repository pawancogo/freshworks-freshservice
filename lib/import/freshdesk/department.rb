module Import::Freshdesk::Department

 class CompanyProp < Import::FdSax
   element :description
   element :id
   element :name
   element :domains
 end

  def save_departments(company_xml)
    department_prop = CompanyProp.parse(company_xml)
    department = @current_account.departments.find_by(name: department_prop.name)
    unless department
      begin
        department = @current_account.departments.create(name: department_prop.name, description: department_prop.description, domain_names: department_prop.domains)
        BaseRedis::SpamWatcher.incr_value_of_hash_key(import_status_hash(source), 'completed_departments')
      rescue => err
        Rails.logger.info "Exception occured during Departmemt import: #{err.message}"
        raise "Import is terminated due to Department Creation Failed due to #{err.message}" unless department and department.id
      end
    end
    [department_prop.id, department.id]
  end
end

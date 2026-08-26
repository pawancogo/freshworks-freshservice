class FormservFieldsDelete < BaseWorker

  sidekiq_options :queue => :random_jobs, :failures => :exhausted


  def perform(args)
  	account = Account.current
  	return if account.nil?
    args.symbolize_keys!

    if args[:mod] #{:field_id=>"...", :column_name=>"cf_date..", :module=> "employee_onboarding", :current_user_id=>1}
      form = account.send("#{args[:mod]}_form")
      if args[:mod].eql?("vendor") #handled for blob columns
        if args[:column_name].starts_with?("cf_blob")
          Itil::VendorTextFieldData.where(account_id: account.id).each do |form|
            next unless (form[:blob] && form[:blob][args[:column_name]]).present?
            form[:blob].delete(args[:column_name])
            form.update(blob: form[:blob])
          end
        else
          Itil::VendorFieldData.where(account_id: account.id).update_all_in_batches("#{args[:column_name]}=null") 
        end 
      end 
      form.delete_field(args[:field_id])
      form.fields # it has been added for form version update in prod db. Need to optimize this approach by bulk deleting fields and reload it one time # bhooshiek
    else
    	department_form = account.department_form_from_cache
  	  DepartmentFormFieldData.where(account_id: account.id).update_all_in_batches("#{args[:column_name]}=null")
  	  department_form.delete_field(args[:field_id])
  	  account.clear_department_form_from_cache
    end
  end

end

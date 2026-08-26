# frozen_string_literal: true

module ContactFieldsHelper

	def create_contact_field options
    contact_field = ContactField.create_field options
    @account.contact_form.clear_contact_fields_cache
    contact_field
	end

	def custom_field_params
		[
			{ field_type: 'custom_paragraph', label: 'Testimony', required_in_portal: 'true', editable_in_signup: 'true' },
			{ field_type: 'custom_text', label: 'Linetext', editable_in_signup: 'true' },
			{ field_type: 'custom_number', label: 'Agt Count', visible_in_portal: 'false' },
			{ field_type: 'custom_phone_number', label: 'Fax'},
			{ field_type: 'custom_url', label: 'File URL', editable_in_portal: 'false' },
			{ field_type: 'custom_date', label: 'Date', label_in_portal: 'Calendar' },
			{ field_type: 'custom_checkbox', label: 'Show all ticket', required_in_portal: 'true' },
			{ field_type: 'custom_text', label: 'Linetext with regex validation',
				field_options: { regex: { pattern: '(desk|service)', modifier: 'i' }},
				editable_in_signup: 'true' },
       { field_type: 'custom_dropdown', label: 'Category',
        custom_field_choices_attributes: [ { value: 'First', position: 1, _destroy: 0 },
                                              { value: 'Second', position: 2, _destroy: 0 },
                                              { value: 'Third', position: 3, _destroy: 0 },
                                              { value: 'Tenth', position: 4, _destroy: 0 }]}
      ]
    end

    def cf_params options = {}
      {
       field_options: options[:field_options] || {},
       field_type: options[:field_type],
       label: options[:label],
       label_in_portal: options[:label_in_portal] || options[:label],
       action: options[:action],
       required_for_agent: options[:required_for_agent] || false,
       visible_in_portal: options[:visible_in_portal] || true,
       editable_in_portal: options[:editable_in_portal] || true,
       required_in_portal: options[:required_in_portal] || false,
       editable_in_signup: options[:editable_in_signup] || false,
       required_for_admin: options[:required_for_admin] || false,
       id: nil, custom_field_choices_attributes: options[:custom_field_choices_attributes] || [], position: rand(15..1000),
       user_field_group_id: options[:user_field_group_id] || UserFieldGroup.find_by(name: UserFieldGroup::ADDITIONAL_INFORMATION_GROUP_NAME).id,
      }
    end

   def date_time
    @dt ||= Time.now
  end

  def contact_params options = {}
    {
      "cf_linetext"=> options[:linetext] || "", 
      "cf_testimony" => options[:testimony] || "", 
      "cf_show_all_ticket" => options[:all_ticket] || "", 
      "cf_agt_count" => options[:agt_count] || "", 
      "cf_fax" => options[:fax] || "", 
      "cf_file_url" => options[:url] || "", 
      "cf_date" => options[:date] || "", 
      "cf_linetext_with_regex_validation" => options[:text_regex_vdt] || "",
      "cf_category" => options[:category] || ""
    }
  end

  def destroy_custom_fields
    Sidekiq::Testing.inline! do
      contact_custom_field = @account.contact_form.all_fields.where(["column_name != ?", "default"])
      contact_custom_field.each { |field| field.delete_field }
      @account.contact_form.clear_contact_fields_cache
    end
  end

  def create_user_field_group(visibility, admin_role1, admin_role2)
    view_access_role_ids = [admin_role1.id]
    edit_access_role_ids = [admin_role2.id]
    UserFieldGroup.create!(label: 'delete test', visibility: visibility, view_access_role_ids: view_access_role_ids, edit_access_role_ids: edit_access_role_ids)
  end
end
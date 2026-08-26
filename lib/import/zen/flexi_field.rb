module Import::Zen::FlexiField

 include Import::CustomField
 include Import::Constants
 
  def set_current_account
    @current_account = Account.current
  end

  def save_zd_custom_fields(file_path, workspace_name = '')
    @current_context = set_current_context(workspace_name)
    ff_def = @current_account.ticket_field_def
    @invalid_fields = []
    zd_ticket_fields_hash = JSON.parse(File.read(file_path))
    position = 100  # Assuming max of 100 fields, hence setting this range for zendesk
    zd_ticket_fields_hash["ticket_fields"].each do |zd_ticket_field_details|
      next unless ZD_FS_FIELD_TYPES_MAPPING[zd_ticket_field_details["type"]]
      import_entry = @current_context.ticket_fields.all_custom_fields.find_by(import_id: zd_ticket_field_details['id'])
      next if import_entry.present?
      create_field(build_field_params(zd_ticket_field_details, position), @current_account)
      position += 1
    end
  end

  def build_field_params (tf_details, position)
     ticket_field_params = {}
     ticket_field_params[:import_id] = tf_details["id"]
     ticket_field_params[:label] = tf_details["title"]
     ticket_field_params[:required] = tf_details["required"]
     ticket_field_params[:visible_in_portal] = tf_details["visible_in_portal"]
     ticket_field_params[:editable_in_portal] = tf_details["editable_in_portal"]
     ticket_field_params[:required_in_portal] = tf_details["required_in_portal"]
     ticket_field_params[:description] = tf_details["description"]
     ticket_field_params.merge!({:position => position , :type => ZD_FS_FIELD_TYPES_MAPPING[tf_details["type"]], :field_type => "custom_#{ZD_FS_FIELD_TYPES_MAPPING[tf_details["type"]]}" })
     if ticket_field_params[:field_type] == 'custom_dropdown'
      ticket_field_params[:picklist_values_attributes] =  tf_details["custom_field_options"].collect{|c| {:value => c["name"]} }
     elsif ticket_field_params[:field_type] == 'custom_multi_select_dropdown'
        ticket_field_params[:picklist_values_attributes] = tf_details['custom_field_options'].collect { |c| { value: c['value'] } }
     end
     ticket_field_params
  end
       
end
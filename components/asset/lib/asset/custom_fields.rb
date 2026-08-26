class Asset::CustomFields 
 
  include Itil::CustomFieldMethods 
  attr_reader :invalid_fields
 
  def self.group_fields(ancestors)
      array = Array.new
      ancestors.each_with_index do |ancestor,index|
        localHash = {
          name:  ancestor.name ,
          label:  ancestor.label,
          citypefield:  (index == ancestors.length - 1) ? ancestor.ci_type_fields.map do |field|
            {
              field_type:              field.field_type,
              id:                      field.id,
              name:                    field.name,
              description:             field.description,
              position:                field.position,
              active:                  field.active,
              required:                field.required,
              label:                   field.label,
              ci_type_id:              field.ci_type_id,
              table_name:              field.table_name,
              col_type:                field.col_type,
              column_name:             field.column_name,
              field_options:           field.field_options,
              dom_type:                field.dom_type,
              choices:                 get_choices(field),
              levels:                  field.levels,
              level_three_present:     field.level_three_present
            }
          end : (ancestor.ci_type_fields).map do |field|   {
              id:                      field.id
            }
            end
            }
        array << localHash
      end
      array
    end
 
    def initialize(current_account, ci_type, params)
      #for manipulation occupied coluns in new case not for edit case and  #capturing error occured
      @invalid_fields =[]
      @parent_action, @account,  @parent = params[:action] ,current_account, ci_type
      @custom_field_obj = @parent.all_ci_type_fields
      @custom_field_permit_keys = [
        :field_type, :name, :description, :position, :active, :required, :label, :ci_type_id,
        :table_name, :col_type, :column_name, :field_options, :choices
      ]
      @custom_nested_field_permit_keys = [:label, :description, :level, :table_name, :column_name, :api_name]
    end
 
    def ff_meta_data(field_details,ci_type_id=nil)
      type = field_details.delete(:type)
      ci_type = @parent
      type = 'lookup' if type.eql?('dropdown') && field_details[:field_type] == 'custom_lookup'
      ci_type_fields = @custom_field_obj.includes(:all_nested_fields).where(col_type: Cmdb::CiTypeField::FIELD_COLUMN_MAPPING[type][0])
      used_columns = get_used_columns(ci_type_fields,field_details)
      # Remove after the asset type hierarchy migration completed.
      (type.eql?('date') && ci_type.is_computer?) ? used_columns << 'datetime_ci_07' : used_columns
      available_columns = Cmdb::CiTypeField::FIELD_COLUMN_MAPPING[type][1] - used_columns
      field_details[:table_name] ||= "cmdb_ci_level_#{ci_type.depth}_fields"
      field_details[:column_name] ||= available_columns.first
  end
 
  private 
 
  def self.levels
    nested_ci_fields.map{ |l| { :id => l.id, :label => l.label,
      :description => l.description, :level => l.level, :position => 1,
      :type => "dropdown" } } if field_type == "nested_field"
  end
 
  def self.get_choices(field)
    case field.field_type
      when "nested_field" then
        field.nested_choices
      when "default_asset_state" then
        field.state_values
      when "default_product","default_vendor","default_domain","default_installed_machine", "default_aws_account", "default_aws_region" then
        [["-- Choose --",0]]
      else
          field.choices
    end
  end

  def edit_custom_field_permit_keys(field_details)
    fields = instance_variable_get('@custom_field_permit_keys')
    return field_details unless fields

    allowed_fields = fields - %i(name)
    ActionController::Parameters.new(field_details).slice(*allowed_fields).permit!
  end
end
 

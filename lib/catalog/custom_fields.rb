class Catalog::CustomFields 

include Itil::CustomFieldMethods 
attr_reader :invalid_fields
include Catalog::V1Methods

  def self.group_fields(item = nil ,localHash ={})
    array = Array.new
    item_fields = item.visible_fields unless item.nil?
      localHash = {
        :name =>  "Catalog Item custom fields",
        # if new item or item with out custom fields will pass empty hash.
        :itemtypefield => ( item_fields.blank? ) ? {} : item_fields.map do |field|
          {
            :id                     => field.id,
            :name                   => field.name,
            :label                  => field.label,
            :description            => field.description,
            :item_id                => field.item_id,
            :column_name            => field.column_name,
            :field_type             => field.field_type,
            :dom_type               => field.dom_type,
            :position               => field.position,
            :required               => field.required,
            :visible_in_portal      => field.visible_in_portal,
            :choices                => get_choices(field),
            :deleted                => field.deleted,
            :levels                 => field.levels,
            :level_three_present    => field.level_three_present,
            :date_only              => set_date_option(field)
          }
      end
    }
    array << localHash
  end
  
  def initialize(current_account, item, params,custom_field_action)
    #for manipulation occupied coluns in new case not for edit case and  #capturing error occured
    @occupied_columns,  @invalid_fields =[], [] 
    @parent_action, @account,  @parent = params[:action] ,current_account, item
    @custom_field_obj = @parent.catalog_item_fields
    self.set_position(custom_field_action,convert_to_db_format(params.delete :jsonData))
  end

  # matching the columns for custom field
  def ff_meta_data(field_details, item_id=nil)
    type = field_details.delete(:type)
    if (@parent_action == 'update')
      custom_fields = @custom_field_obj.includes(:all_nested_fields)
        .where(col_type: Catalog::ItemConstants::FIELD_COLUMN_MAPPING[type][0])
      used_columns = get_used_columns(custom_fields,field_details)
      available_columns = Catalog::ItemConstants::FIELD_COLUMN_MAPPING[type][1] - used_columns
    else
      available_columns = Catalog::ItemConstants::FIELD_COLUMN_MAPPING[type][1] - @occupied_columns
      @occupied_columns << available_columns.first
    end
    field_details[:column_name] = available_columns.first
  end

#revisit - perfomance
    #  setting position based on parent association id and account id. Default field position will be  set first
  def set_position(custom_field_action,jsondata)
    field_destroy = false
    jsondata.each_with_index do |f_d, i|
        unless f_d[:position] && (f_d[:position] == (i+1))
          f_d[:position] = i+1
          f_d[:action] ||= custom_field_action
        end
        unless (default_action = f_d.delete(:action)).nil?
          send("#{default_action}_field", f_d)
          field_destroy ||= true if default_action == "delete"
        end
    end
     SidekiqWorker.enqueue(NullifyCustomFields::CatalogItemBulk,{
      :item_id => @parent.id}) if field_destroy
  end

  def delete_field(field_details)
    f_to_del =@custom_field_obj.visible.find field_details[:id]
    if f_to_del
      f_to_del.update_attribute(:deleted, true)
    end
  end

  private

  def self.get_choices(field)
    case field.field_type
      when "nested_field" then
        field.nested_choices
      else
        field.choices
    end
  end

  def self.set_date_option(field)
    return false if field.field_options.nil?
    return field.field_options["date_only"]
  end
end
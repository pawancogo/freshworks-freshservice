module FieldTestHelper
  include Import::CustomField

  def create_and_fetch_nested_field(params = {})
    level1_label = params[:level1_label] || SafeCustomFieldLabel.generate
    level2_label = params[:level2_label] || SafeCustomFieldLabel.generate
    level3_label = params[:level3_label] || SafeCustomFieldLabel.generate
    field_options = params[:field_options] || {}
    display_to_requesters = !!params[:display_to_requesters] 
    required = params[:required] || false
    required_for_closure = params[:required_for_closure] || false
    visible_in_portal = !!params[:visible_in_portal] 
    editable_in_portal = !!params[:editable_in_portal] 
    required_in_portal = params[:required_in_portal] || false
    position = params[:position] || Account.current.ticket_fields.unscope(:includes).last.position + 1
    choices = params[:choices] || nested_field_choices
    nested_field_details = {:type=>"dropdown", :label=> level1_label, :field_type=>"nested_field", :field_options=>field_options, 
            :display_to_requesters=>display_to_requesters, :label_in_portal=>level1_label, :description=>"", 
            :required=>required, :required_for_closure=>required_for_closure, :visible_in_portal=>visible_in_portal, :editable_in_portal=>editable_in_portal,
            :required_in_portal=>required_in_portal, :levels=>[{"label"=>level2_label, "label_in_portal"=>level2_label, "description"=>"", "position"=>1,"level"=>2, 
            "type"=>"dropdown"}, {"label"=>level3_label,"label_in_portal"=>level3_label, "description"=>"", "level"=>3,"position"=>1,
            "type"=>"dropdown"}], :position=> position, :choices=> choices}
    # Import::CustomField#create_field expects @invalid_fields (set in import_flexifields); init for direct test use.
    @invalid_fields = []
    create_field(nested_field_details,Account.current)
    clear_cache
    Account.current.ticket_fields.unscope(:includes).where(label: level1_label).first
  end

  def create_and_fetch_dropdown_field(params = {})
    label = params[:label] || SafeCustomFieldLabel.generate
    position = params[:position] || Account.current.ticket_fields.unscope(:includes).last.position + 1
    field_options = params[:field_options] || {"section_present"=>false}
    display_to_requesters = !!params[:display_to_requesters]  
    editable_in_portal = !!params[:editable_in_portal]  
    visible_in_portal = !!params[:visible_in_portal]  
    required = params[:required] || false
    required_for_closure = params[:required_for_closure] || false
    required_in_portal = params[:required_in_portal] || false
    choices = params[:choices] || [{"value"=>"First Choice", "position"=>1}, {"value"=>"Second Choice", "position"=>2}]
    dropdown_field_details =  {type: "dropdown", label: label, field_type: "custom_dropdown", field_options: field_options,
    display_to_requesters: display_to_requesters, label_in_portal: label,required: required, required_for_closure: required_for_closure, visible_in_portal: visible_in_portal, 
    editable_in_portal: editable_in_portal, required_in_portal: required_in_portal,position: position, choices: choices, picklist_values_attributes: choices}
    @invalid_fields = []
    create_field(dropdown_field_details,Account.current)
    clear_cache
    Account.current.ticket_fields.unscope(:includes).where(label: label).first
  end

  def clear_cache(account_id=Account.current.id)
    key = MemcacheKeys.key(:ticket_fields, account_id)
    MemcacheKeys.delete_from_cache key
  end

  def nested_field_choices
    [
      {
        'label' => 'category 1',
        'value' => 'category 1',
        'nested_options' => [
          { 'label' => 'subcategory 1', 'value' => 'subcategory 1', 'nested_options' => [{ 'label' => 'item 1', 'value' => 'item 1', 'nested_options' => [] }, { 'label' => 'item 2', 'value' => 'item 2',  'nested_options' => [] }]},
          { 'label' => 'subcategory 2', 'value' => 'subcategory 2', 'nested_options' => [{ 'label' => 'item 1', 'value' => 'item 1', 'nested_options' => [] }, {'label' => 'item 2', 'value' => 'item 2', 'nested_options' => [] }]},
          { 'label' => 'subcategory 3', 'value' => 'subcategory 3', 'nested_options' => [] }
        ]
      },
      {
        'label' => 'category 2',
        'value' => 'category 2',
        'nested_options' => [
          { 'label' => 'subcategory 1', 'value' => 'subcategory 1', 'nested_options' => [{ 'label' => 'item 1', 'value' => 'item 1', 'nested_options' => [] }, { 'label' => 'item 2', 'value' => 'item 2', 'nested_options' => [] }]}
        ]
      }
    ]
  end
end

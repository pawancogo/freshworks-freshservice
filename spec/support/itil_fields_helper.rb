module ItilFieldsHelper
  include Import::CustomField

  def create_custom_field(module_name, params={})
    # Align Account.current with @account. spec_helper may restore a leaked Account.current
    # that differs from @account; Itil::CustomFormField.default_scope then hides the parent
    # when NestedField resolves custom_form_field and set_module_type sees nil (order-flaky).
    @account.make_current

    c_field = FactoryBot.build("itil_#{module_name}_field".to_sym,
                                label: Faker::Lorem.characters(number: 30),
                                description: Faker::Lorem.sentence(word_count: 2),
                                type: "Itil::#{module_name.camelize}Field",
                                field_type: params[:field_type] || "custom_dropdown",
                                account_id: @account.id, workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace.try(:display_id))
    c_field.name = params[:name] ? params[:name] : c_field.label.is_a?(String) ? field_name(c_field.label, @account) : field_name(Faker::Lorem.characters(number: 30), @account)
    c_field.save

    if(c_field.field_type == "nested_field")
      create_nested_field_records(module_name, c_field)
    elsif(c_field.field_type == "custom_dropdown") 
      (1..2).each do |num| generate_picklist(c_field.id, "Itil::CustomFormField",num) end
    end
    ws = c_field.workspace.make_current
    Account.current.safe_send("clear_#{module_name}_fields_from_cache")
    create_pcr_field_mapping(@account.id, { workspace_id: ws.display_id, type: "Itil::#{module_name.camelize}Field".constantize })
    Workspace.current.safe_send("#{module_name}_fields").reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Itil::#{module_name.camelize}Field", workspace_id: ws.display_id)
    c_field
  end

  def create_nested_field_records(_module_name, cf)
    (2..3).each do |num|
      # Build via parent association so `custom_form_field` is present in memory before
      # `set_module_type` runs. A bare FK load uses Itil::CustomFormField's account
      # default_scope (Account.current); when that mismatches @account, the association
      # is nil and validation raises NoMethodError — order-dependent in specs.
      nested_field = cf.nested_fields.build(
        account_id: @account.id,
        workspace_id: cf.workspace_id,
        label: Faker::Lorem.characters(number: 30),
        level: num
      )
      # Force parent on the association so validation does not lazy-load via
      # Itil::CustomFormField's account default_scope (nil when Account.current != @account).
      nested_field.custom_form_field = cf
      nested_field.name = field_name(nested_field.label, @account)
      nested_field.save
    end
    n_value = generate_picklist(cf.id, "Itil::CustomFormField",1)
    p_value = generate_picklist(n_value.id, "Itil::PicklistValue",1)
    (1..2).each do |num| generate_picklist(p_value.id, "Itil::PicklistValue", num) end
    n_value = generate_picklist(cf.id, "Itil::CustomFormField",2)
    p_value = generate_picklist(n_value.id, "Itil::PicklistValue",1)
    (1..2).each do |num| generate_picklist(p_value.id, "Itil::PicklistValue", num) end
  end

  def generate_picklist(p_id, p_type, pos)
    pickable = find_pickable_for_picklist(p_id, p_type)
    picklist_value = FactoryBot.build(:itil_picklist_value,
                                      pickable: pickable,
                                      position: pos,
                                      value: Faker::Lorem.characters(number: 30),
                                      account_id: @account.id)
    picklist_value.save
    picklist_value
  end

  def find_pickable_for_picklist(p_id, p_type)
    record = p_type.constantize.unscoped.find_by!(id: p_id, account_id: @account.id)
    preload_picklist_pickable_chain(record) if record.is_a?(Itil::PicklistValue)
    record
  end

  def preload_picklist_pickable_chain(picklist_value)
    return picklist_value if picklist_value.pickable.present?

    parent = picklist_value.pickable_type.constantize.unscoped.find_by(
      id: picklist_value.pickable_id, account_id: @account.id
    )
    picklist_value.pickable = parent
    preload_picklist_pickable_chain(parent) if parent.is_a?(Itil::PicklistValue)
    picklist_value
  end
end

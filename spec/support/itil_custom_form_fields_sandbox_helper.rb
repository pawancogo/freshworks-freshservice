# frozen_string_literal: true

module ItilCustomFormFieldsSandboxHelper
  ACTIONS = [:added, :deleted, :modified]

  def customformfield_data
    customformfield_data = {"itil/custom_form_field": {deleted: {}, modified: {}, added: {}}}
    ACTIONS.each do |action|
     data = send("#{action}_customformfield_data")
     if data.empty?
       customformfield_data[:"itil/custom_form_field"].delete(action)
     else
       customformfield_data[:"itil/custom_form_field"][action] = data
     end
   end
    customformfield_data
  end

  def added_customformfield_data
    added_customformfield_data = {}
    custom_field = create_custom_field_sandbox('change'.freeze, {field_type: 'custom_dropdown', account_id: Account.current.id})
    added_customformfield_data.merge!({"#{custom_field.id}.txt": Hash[custom_field.attributes.except('account_id', 'created_at', 'updated_at')]})
    added_customformfield_data
  end

  def modified_customformfield_data
    [:change_type, :priority , :impact , :risk ].each do |field|
      change_fields = Account.current.change_fields.find_by(field_type: "default_#{field}")
      return {} if change_fields.nil?
      old_value = change_fields.label
      old_field_options = change_fields.field_options
      change_fields.label = Faker::Name.name
      options = case(field)
                  when :change_type
                    [ {'value' => 'Minor', 'enabled' => true, 'option_id' => 1}, {'value' => 'Standard changed', 'enabled' => false, 'option_id' => 2},
                    {'value' => 'Major', 'enabled' => false, 'option_id' => 3}, {'value' => 'Emergency', 'enabled' => false, 'option_id' => 4}]
                  when :priority
                    [ {'value' => 'Low', 'option_id' => 1}, {'value' => 'Medium changed', 'option_id' => 2},
                    {'value' => 'High', 'option_id' => 3}, {'value' => 'Urgent', 'option_id' => 4}]
                  when :impact
                    [ {'value' => 'Low', 'option_id' => 1}, {'value' => 'Medium changed', 'option_id' => 2},
                    {'value' => 'High', 'option_id' => 3}]
                  when :risk
                    [ {'value' => 'Low changed', 'option_id' => 1}, {'value' => 'Medium', 'option_id' => 2},
                    {'value' => 'High', 'option_id' => 3}]
                end
      change_fields.field_options = {'choices' => options}
      change_fields.save ? [{"#{change_fields.id}.txt": {label: [old_value, change_fields.label], field_options: [old_field_options, change_fields.field_options]}}] : []
    end
  end

  def deleted_customformfield_data
    change_fields = Account.current.change_fields.first
    return {} if change_fields.nil?
    deleted_data = {"#{change_fields.id}.txt": Hash[change_fields.attributes.except('account_id', 'created_at', 'updated_at')]}
    change_fields.destroy ? deleted_data : {}
  end

  def create_custom_field_sandbox(module_name, params = {})
    c_field = FactoryBot.build("itil_#{module_name}_field".to_sym,
                                label: Faker::Lorem.characters(number: 30),
                                description: Faker::Lorem.sentence(word_count: 2),
                                type: "Itil::#{module_name.capitalize}Field",
                                field_type: params[:field_type] || 'custom_dropdown',
                                account_id: params[:account_id]
                                        )
    c_field.name = field_name(c_field.label, Account.current)
    c_field.save
    if(c_field.field_type == 'nested_field')
      create_nested_field_records(module_name, c_field)
    elsif(c_field.field_type == 'custom_dropdown')
      (1..2).each { |num| generate_picklist(c_field.id, 'Itil::CustomFormField', num) }
    end
    c_field
  end

  def generate_picklist(p_id, p_type, pos)
    pickable = find_pickable_for_picklist(p_id, p_type)
    picklist_value = FactoryBot.build(:itil_picklist_value,
                                      pickable: pickable,
                                      position: pos,
                                      value: Faker::Lorem.characters(number: 30),
                                      account_id: Account.current.id)
    picklist_value.save
    picklist_value
  end

  def find_pickable_for_picklist(p_id, p_type)
    record = p_type.constantize.unscoped.find_by!(id: p_id, account_id: Account.current.id)
    preload_picklist_pickable_chain(record) if record.is_a?(Itil::PicklistValue)
    record
  end

  def preload_picklist_pickable_chain(picklist_value)
    return picklist_value if picklist_value.pickable.present?

    parent = picklist_value.pickable_type.constantize.unscoped.find_by(
      id: picklist_value.pickable_id, account_id: Account.current.id
    )
    picklist_value.pickable = parent
    preload_picklist_pickable_chain(parent) if parent.is_a?(Itil::PicklistValue)
    picklist_value
  end
end

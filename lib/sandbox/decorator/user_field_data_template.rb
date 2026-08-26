# frozen_string_literal: true
class Sandbox::Decorator::UserFieldDataTemplate
  def decorate_data(data)
    unless @fields.present?
      current_account = Account.current
      manager = current_account.contact_form.fields.detect { |f| f.name == "reporting_manager" }
      @manager_column = ContactFieldData.reporting_manager
      manager.column_name = @manager_column
      @fields = current_account.contact_form.fields.select { |cf| cf.custom_field? }
      @fields << manager
    end
    handle_custom_field_data(data)
  end

  def handle_custom_field_data(data)
    current_account = Account.current
    data.keys.each do |key|
      field = @fields.detect { |f| f.column_name.to_sym.eql?(key) }
      value = data.delete(key)
      next unless field
      if field.column_name.to_sym.eql?(@manager_column) && value
        old_value = current_account.users.where(id: value[0]).first.try(:name) if value[0]
        new_value = current_account.users.where(id: value[1]).first.try(:name) if value[1]
        value = [old_value, new_value]
      end
      data[field.id] = value
    end
    data
  end
end

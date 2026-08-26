# frozen_string_literal: true
module Itil
  module ItilFieldsHelper
    def create_custom_itil_field(module_name, name, params = {})
      c_field = FactoryBot.build("itil_#{module_name}_field".to_sym,
                                 label: params[:label],
                                 name: "#{name}_#{@account.id}",
                                 description: 'Test description',
                                 type: "Itil::#{module_name.camelize}Field",
                                 field_type: params[:field_type],
                                 field_options: params[:field_options],
                                 account_id: @account.id,
                                 workspace_id: Workspace.current.display_id,
                                 workspace_field_mappings: [Itil::CustomFormFieldWsMapping.new(workspace_id: Workspace.current.display_id)]
      )
      c_field.save
      key = MemcacheKeys.multi_key("all_#{module_name}_fields".to_sym, @account.id, Workspace.current.display_id)
      MemcacheKeys.delete_from_cache(key)
    end
  end
end

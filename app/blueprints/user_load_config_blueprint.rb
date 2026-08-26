# frozen_string_literal: true
class UserLoadConfigBlueprint < ApplicationBlueprint
  view :associated_skeleton do
    fields :load_limit, :module_name, :last_assigned_at
  end

  view :module_load_config do
    fields :load_limit, :module_name
  end
end

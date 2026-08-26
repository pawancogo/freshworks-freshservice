# frozen_string_literal: true

class DataMigrationMappingBlueprint < ApplicationBlueprint
  view :private_index do
    include_view :skeleton
    fields  :source_workspace_id, :target_workspace_id, :group_mappings
  end
end

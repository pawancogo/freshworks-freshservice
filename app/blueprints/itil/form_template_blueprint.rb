# frozen_string_literal: true

class Itil::FormTemplateBlueprint < ApplicationBlueprint
  # To be used for pushing central specific payload
  view :central_skeleton do
    include_view :skeleton
    fields :name, :template_type, :template_data, :es_access_type, :es_group_accesses, :workspace_id, :description
  end
end

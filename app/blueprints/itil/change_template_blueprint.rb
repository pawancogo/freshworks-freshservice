# frozen_string_literal: true

module Itil
  class ChangeTemplateBlueprint < ApplicationBlueprint
    view :private_api_index do
      include_view :basic
      fields :name, :type, :workspace_id
    end

    view :private_api_show do
      include_view :basic
      fields :name, :description
    end
  end
end

# frozen_string_literal: true

module DocumentGenerator
  class DocumentTemplateFormBlueprint < ApplicationBlueprint
    view :private_api do
      field :version
      association :fields, blueprint: DocumentTemplateFieldBlueprint, view: :show
    end

    view :config_export do
      association :fields, blueprint: DocumentTemplateFieldBlueprint, view: :config_export
    end
  end
end

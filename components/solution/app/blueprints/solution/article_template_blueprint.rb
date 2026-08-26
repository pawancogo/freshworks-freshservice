# frozen_string_literal: true
module Solution
  class ArticleTemplateBlueprint < ApplicationBlueprint
    view :show do
      fields :id, :title, :description, :content, :created_at, :updated_at
      field(:usage_count) do |template, options|
        options[:usage_count_map][template.id].to_i
      end
      field :created_by_id, name: :created_by
      field :modified_by_id, name: :modified_by
    end
  end
end

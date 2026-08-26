# frozen_string_literal: true

module Dashboard
  class WidgetBlueprint < ApplicationBlueprint
    view :widget_details_view do
      fields :id, :module_type, :name, :active
      field :widget_type, name: :type
      field(:x) { |obj| obj.grid_config['x'] }
      field(:y) { |obj| obj.grid_config['y'] }
      field(:height) { |obj| obj.grid_config['height'] }
      field(:width) { |obj| obj.grid_config['width'] }
      field :config_data do |obj|
        obj.config_data.merge!(obj.filter_id.nil? ? {} : { filter_id: obj.filter_id })
      end
    end
  end
end

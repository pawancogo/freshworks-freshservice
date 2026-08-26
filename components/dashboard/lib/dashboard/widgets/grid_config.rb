# frozen_string_literal: true

module Dashboard::Widgets
  module GridConfig
    GRID_ATTRIBUTES = [:x, :y, :height, :width].freeze
    GRID_ATTRIBUTES.each do |attribute|
      define_method("#{attribute}=") do |updated_value|
        merge_grid_config("#{attribute}" => updated_value)
      end
    end

    def grid_config=(value)
      write_attribute(:grid_config, value.to_json) unless value.nil?
    end

    def grid_config
      JSON.parse(read_attribute(:grid_config)) if read_attribute(:grid_config)
    end

    private

    def merge_grid_config(updated_config)
      self.grid_config = HashWithIndifferentAccess.new((grid_config || {}).merge(updated_config))
    end
  end
end

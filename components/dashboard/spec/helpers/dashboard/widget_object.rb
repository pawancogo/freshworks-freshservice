# frozen_string_literal: true

class WidgetObject
  include Dashboard::Constants

  CONFIG_OPTION_DEFAULTS = {
    filter_id: 'unresolved',
    threshold_min: 100,
    representation: 0,
    categorised_by: 4,
    group_ids: [1],
    product_id: 1,
    date_range: 2,
    metric: 2,
    metric_type: 1
  }.freeze

  attr_accessor :name, :type, :grid_config, :config_data, :module_type, :filter_id, :id

  def initialize(widget_name, type, options)
    @name = widget_name
    @type = type
    @grid_config = widget_grid_config
    @module_type = options[:module_type]
    @config_data = build_widget_configuration(type, options)
    @filter_id = options[:filter_id]
  end

  def widget_grid_config
    { x: 0, y: 0, height: 2, width: 2 }
  end

  def build_widget_configuration(type, options)
    options = options.present? ? options : CONFIG_OPTION_DEFAULTS
    options.slice(*Dashboard::Constants.const_get("#{WIDGET_MODULES_BY_NAME[type].upcase}_ATTRIBUTES")) if WIDGET_MODULES_BY_NAME[type].eql?('scorecard')
    options
  end

  def construct_widget_hash(req_type)
    {
      name: name,
      module_type: module_type
    }.merge(req_type == :db ? { widget_type: type, config_data: config_data, filter_id: filter_id}.merge!(grid_config) : { id: rand(100), type: type, config_data: config_data }.merge(grid_config.symbolize_keys))
  end
end

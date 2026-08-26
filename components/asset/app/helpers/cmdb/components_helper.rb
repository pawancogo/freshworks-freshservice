module Cmdb::ComponentsHelper

  CHART_COLOR = [:red, nil, nil, nil, :nil, :green, :green].freeze
  CHART_CANDIDATES = [Asset::ComponentConstants::COMP_CONFIG[:input_unit][:id], 
                      Asset::ComponentConstants::COMP_CONFIG[:output_unit][:id],
                      Asset::ComponentConstants::COMP_CONFIG[:marker_supply_unit][:id]].freeze

  def component_fields_view(c_value, component)
    hardware_type = component.config
    arr= []
    i=0
    c_value.each do |k,v|
      if v.present? && !(hardware_type[:except] || []).include?(k.to_sym)
        val = if ["capacity", "free_space"].include?(k)
          unit_conversion(v)
        elsif(Asset::ComponentConstants.const_defined?(constant_name = "#{k.upcase}_MAPPINGS"))
          mappings_constant = Asset::ComponentConstants.const_get(constant_name)
          mappings = mappings_constant[component.config_key.to_s] if(mappings_constant.is_a?(Hash))
          (mappings.blank? || (v_to_i = v.to_i).zero?) ? v : mappings[v_to_i - 1]
        else
          v
        end
        str = "<span>#{content_tag(:label, hardware_type[:fields][k.to_sym].to_s+":")} #{content_tag(:span, val)}"
        str << (has_chart?(component) ? ("</span><br />") : (((i+1)%2 == 0) ? "</span><br />" : ",</span> "))
        arr <<  str
        i += 1
      end
    end
    arr.join.chomp("<br />").strip.chomp(",")
  end

  def component_fields_percent_circle(c_value)
    current_level = c_value["current_level"].to_f
    max_capacity = c_value["max_capacity"].to_f
    percentage = (current_level > max_capacity) ? 100.0 : ((current_level < 0 || max_capacity == 0) ? 0.0 : ((current_level / max_capacity * 100).round(1)))
    percent="percent#{percentage.to_i}"
    color = CHART_COLOR[(percentage/15)]
    str="<div class='clearfix' id='percentCircle'><div class='c100 #{percent} small #{color}'><span>#{percentage}%</span><div class='slice'><div class='bar'></div><div class='fill'></div></div></div><br />"
    str.to_s.chomp("<br />").strip.chomp(",")
  end

  def unit_conversion(value)
    #((value.to_f < 1024) ? "#{value.to_f.round(2)} MB" : "#{(value.to_f/1024).round(2)} GB")
    "#{(value.to_f).round(2)} GB"
  end

  def processor_display_name(value)
    "#{value['manufacturer']} #{value['model']} #{t('cmdb.components.processor')}"
  end

  def memory_display_name(value)
    speed = value['speed'] ? "@ #{value['speed']}" : ""
    capacity = value['capacity'].present? ? unit_conversion(value['capacity']) : ""
    "#{value['manufacturer']} #{capacity} #{value['model']} #{speed}"
  end

  def network_adapter_display_name(value)
    "#{value['nic']} Network Adapter"
  end

  def hard_disk_display_name(value)
    capacity = value['capacity'].present? ? unit_conversion(value['capacity']) : ""
    "#{capacity} #{value['model']} #{t('cmdb.components.hard_disk')}"
  end

  def logical_drive_display_name(value)
    "#{value['drive_name']}"
  end

  %W(datastore input_unit output_unit interface marker_supply_unit).each do |component|
    define_method("#{component}_display_name") do |value|
      value['name']
    end
  end

  def has_chart?(component)
    CHART_CANDIDATES.include?(component.component_type) 
  end
end

# frozen_string_literal: true

class Export::DefaultReports::Helper::LayoutBuilder
  # configure Layout
  def self.configure_layout(widgets, reports_meta, width, height, per_row, distinct_widgets, padding = 0)
    layout_array = []
    report_id_arr = []
    x = 0
    y = padding
    count = 0
    widgets.each do |widget|
      count += 1
      layout_array << get_layout(widget, x, y, width, height)
      # puts("\n name: #{widget[:title]}, X: #{x}, Y: #{y}, W: #{width}, H: #{height} ")
      x += width
      y += height if x == (per_row * width) || (count == widgets.size)
      x %= (per_row * width)
      report_id_arr << get_id_hash(widget)
    end

    # distinct widgets on new line
    x = 0
    y += padding
    # 3 distinct widgets- ticket by type, priority and source
    distinct_widgets.each do |distinct_widget|
      layout_array << get_layout(distinct_widget, x, y, 4, 6)
      x += 4
      report_id_arr << get_id_hash(distinct_widget)
    end
    reports_meta[:reportsMeta][0][:layout][0][:layout] = layout_array
    reports_meta[:reportsMeta][0][:layout][0][:reportIds] = report_id_arr
  end

  private

  def self.get_layout(widget, x_cord, y_cord, width, height)
    {
      "i": widget[:existingId].to_s,
      "x": x_cord,
      "y": y_cord,
      "w": width,
      "h": height,
    }
  end

  def self.get_id_hash(widget)
    {
      "id": widget[:existingId]
    }
  end
end

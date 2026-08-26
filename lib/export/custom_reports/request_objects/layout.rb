# frozen_string_literal: true

class Export::CustomReports::RequestObjects::Layout < Blueprinter::Base
  view :custom_report do
    field :title do |layout, _options|
      layout[:page_title]
    end
    field :reportIds do |layout, _options|
      ids = []
      layout[:widget_ids].each do |id|
        ids << {
          id: id,
          sync: true
        }
      end
      ids
    end
    field :layout do |layout, _options|
      layouts = []
      y = 0
      h = 5
      layout[:widget_ids].each do |id|
        layouts << {
          i: "#{id}",
          x: 0,
          y: y,
          w: 12,
          h: h
        }
        y += 5
        h += 2
      end
      layouts
    end

    field :layoutMode do |_layout, _options|
      {
        mode: 'Landscape',
        aspectRatio: {
          width: 16,
          height: 9
        },
        gridMode: 'SHOW_GRID_ON_SNAP'
      }
    end

    field :applyDateRangeDimensionToPageReports do |_layout, _options|
      true
    end
  end
end

# frozen_string_literal: true

class Export::DefaultReports::CommonMeta::Styling
  def self.ticket_widget_styling
    {
      "chart": {
        "colors": [
          {
            "type": 'SEQUENTIAL',
            "color": [
              {
                "key": 'sequential1',
                "value": {
                  "colors": %w[#061F26 #0a343f #0e4859 #125d72 #16728b #1a86a5 #1e9bbe #22b0d7 #26c4f1 #2ad9ff]
                },
                "active": true
              },
              {
                "key": 'sequential2',
                "value": {
                  "colors": %w[#141F07 #21340c #2f4810 #3c5d15 #49721a #57861e #649b23 #71b028 #7fc42c #8cd931]
                },
                "active": false
              },
              {
                "key": 'sequential3',
                "value": {
                  "colors": %w[#30140F #502119 #702f23 #903c2d #b04937 #d05741 #f0644b #ff7155 #ff7f5f #ff8c69]
                },
                "active": false
              },
              {
                "key": 'sequential4',
                "value": {
                  "color": 'rgba(98, 169, 189, 1)',
                  "colors": ['rgba(98, 169, 189, 1)', '#a3ffff', '#e5ffff', '#ffffff', '#ffffff', '#ffffff', '#ffffff', '#ffffff', '#ffffff', '#ffffff'],
                  "custom": true
                },
                "active": false
              }
            ]
          }
        ],
        "custom": true
      },
      "header": {
        "color": 'rgba(17, 19, 21, 1)'
      },
      "widget": {
        "border": 'ALL',
        "bgColor": 'rgba(255, 255, 255, 1)',
        "opacity": 100,
        "borderColor": 'rgba(230, 232, 235, 1)',
        "borderStyle": '1',
        "borderRadius": '4',
        "borderWeight": '1'
      },
      "padding": {
        "top": '0',
        "left": '0',
        "right": '0',
        "bottom": '0'
      },
      "showHeader": true
    }
  end

  def self.glance_small_widget_style
    {
      "header": {
        "color": 'rgba(17, 19, 21, 1)'
      },
      "widget": {
        "border": 'ALL',
        "bgColor": 'rgba(255, 255, 255, 1)',
        "opacity": 100,
        "borderColor": 'rgba(230, 232, 235, 1)',
        "borderStyle": '1',
        "borderRadius": '4',
        "borderWeight": '1'
      },
      "padding": {
        "top": '0',
        "left": '0',
        "right": '0',
        "bottom": '0'
      },
      "showHeader": false # do not show the headers / widget title for all small widgets in glance report.
    }
  end
end

var ItilCustomReportDetails = (function() {
    var helper_obj = {
        LABEL_MAPPING: {
            'by_date': '{value:%e %b\,%y}',
            'by_week': '{value: %e %b\,%y}',
            'by_month': '{value:%b\, %Y}',
            'by_quarter': '{value:%qtr}'
        },

        getFormattedQuarterDate: function(time){
            var quarter_obj = {1: 'Jan - Mar', 2: 'Apr - Jun', 3: 'Jul - Sep', 4: 'Oct - Dec'};
            return quarter_obj[moment(time).quarter()] + ", " + moment(time).format("YYYY");
        },

        getDataAndRedrawForBarChart: function(trend, redraw, chart, jsondata) {
            var obj = {},
                chart_data = [];
            obj.data = jsondata.data_series[trend]['data'];
            obj.name = jsondata.y_axis_label;
            chart_data.push(obj);
            categories = jsondata.data_series[trend]['labels'];
            if (redraw) {
                chart.xAxis[0].update({
                    categories: categories
                });
                chart.series[0].setData(obj.data);
            } else {
                return {
                    "chart_data": chart_data,
                    "categories": categories
                };
            }
        },

        getDataAndRedrawForLineChart: function(trend, redraw, chart, jsondata) {
            var series = jsondata.data_series[trend];
            if (redraw) {
                chart.xAxis[0].update({
                    labels: {
                        format: this.LABEL_MAPPING[trend]
                    }
                }, false);
                for (i = 0; i < chart.series.length; i++) {
                    chart.series[i].setData(series[i].data);
                }
            } else {
                return series;
            }
        },

        construct_bar: function(jsondata, defaultTrend) {
            var margin = [25, 120, 80, 80],
                self = this,
                point_width = 28;
            var chart, series_data = jsondata.data_series,
                categories = null,
                legend_enabled = true,
                xlabel_enabled = false;

            if (jsondata.chart_type == "bar") {
                margin = [25, 120, 80, 40],
                    point_width = undefined;
            }

            if (jsondata.is_group_by_date) {
                legend_enabled = false, xlabel_enabled = true, margin = [25, 0, 80, 80];
                if(jsondata.chart_type == "bar"){
                    margin = [25, 0, 80, 120];
                }
                var trend = defaultTrend || jQuery('.time-group button:not(.disabled):first').data('trend');

                var data = this.getDataAndRedrawForBarChart(trend, false, undefined, jsondata);
                series_data = data.chart_data;
                categories = data.categories;
            }

            var itilVBarChart = new itilBarChart({
                renderTo: 'chart_result',
                chartData: series_data,
                xAxisCategories: categories,
                yAxis_label: jsondata.y_axis_label,
                xAxisLabel: jsondata.x_axis_label,
                chartType: jsondata.chart_type,
                isPDF: jsondata.is_pdf,
                title: jsondata.title,
                titlexVal: -10,
                titleStyle: {
                    "font-size": "17px",
                    "font-weight": 400,
                    fill: "#323232",
                    color: "#323232"
                },
                xAxisStyle: {
                    "font-size": "13px",
                    fill: "#505050",
                    color: "#505050",
                    "font-weight": "normal"
                },
                yAxisStyle: {
                    "font-size": "13px",
                    fill: "#505050",
                    color: "#505050",
                    "font-weight": "normal"
                },
                margin: margin,
                legendVerticalAlign: 'top',
                legendMarginBottom: 10,
                legendY: 0,
                legendX: -25,
                legendEnabled: legend_enabled,
                xLabelEnabled: xlabel_enabled,
                symbolWidth: 12,
                symbolRadius: 0,
                legendLabelFormatter: function() {
                    var name = this.name;
                    var div = jQuery('<div>');
                    div.append(jQuery('<span>').attr('data-ellipsis', true).text(name));
                    div.append(jQuery('<span>').attr('data-ellipsis', true).text(this.yData[0]));
                    return div.html();
                },
                "plotOptions_series": {
                    shadow: false,
                    cursor: 'pointer',
                    pointWidth: point_width,
                    point: {
                        events: {}
                    },
                    marker: {
                        lineWidth: 1
                    }
                }
            });
            self.chart = new Highcharts.Chart(itilVBarChart.options);
        },

        construct_line: function(jsondata, defaultTrend) {
            var self = this;
            var trend = defaultTrend || jQuery('.time-group .active').data('trend');

            var series_data = self.getDataAndRedrawForLineChart(trend, false, undefined, jsondata);
            var itilLineChart = new lineChart({
                renderTo: 'chart_result',
                chartData: series_data,
                yAxisTitle: jsondata.y_axis_label,
                xAxisLabel: jsondata.x_axis_label,
                isPDF: jsondata.is_pdf,
                title: jsondata.title,
                titleAlign: "left",
                titleStyle: {
                    "font-size": "17px",
                    "font-weight": 400,
                    fill: "#323232",
                    color: "#323232"
                },
                titlexVal: -5,
                legendAlign: "right",
                legendLayout: "vertical",
                legendVerticalAlign: "top",
                legendUseHtml: true,
                legendMarginBottom: 10,
                legendY: 0,
                legendX: 0,
                legendMaxHeight: 280,
                markerEnabled: true,
                margin: [25, 150, 80, 70],
                xAxisStyle: {
                    "font-size": "12px",
                    fill: "#505050",
                    color: "#505050",
                    "font-weight": "normal"
                },
                yAxisStyle: {
                    "font-size": "12px",
                    fill: "#505050",
                    color: "#505050",
                    "font-weight": "normal"
                },
                yAxisTitleXVal : 12,
                "plotOptions_series": {
                    shadow: false,
                    cursor: 'pointer',
                    point: {
                        events: {}
                    },
                    marker: {
                        lineWidth: 1
                    }
                },
                tooltipFormatter: function(){
                    var formatted_date, trend = jQuery('.time-group .active').data('trend');
                    var current_date = new Date(this.x);
                    if(trend == 'by_week')
                    {
                        var week_start_date = moment(current_date);
                        var week_end_date = moment(current_date).add(6,'d');
                        var formatted_start_date  = week_start_date.format('MMM DD');
                        var formatted_end_date = week_end_date.format('MMM DD, YYYY');
                        if(week_start_date.format("YYYY") != week_end_date.format("YYYY")){
                            formatted_start_date = week_start_date.format('MMM DD, YYYY');
                            formatted_end_date = week_end_date.format('MMM DD, YYYY');
                        }
                        formatted_date = formatted_start_date + " - " + formatted_end_date;
                    }                        
                    else if(trend == 'by_month')
                        formatted_date = moment(this.x).format("MMM, YYYY");
                    else if(trend == 'by_quarter')
                        formatted_date = self.getFormattedQuarterDate(this.x);
                    else
                        formatted_date = current_date.toString('MMM dd, yyyy');
                    var s = '<b>' + formatted_date + '</b>';
                    jQuery.each(this.points, function(i, point) {
                      var _point_y = (point.y) % 1 === 0 ? (this.y).toFixed(0) : (this.y).toFixed(2);
                      s += '<br/><span style="color:'+point.series.color+'">'+ point.series.name +'</span>: '+ _point_y;
                    });
                    return s;
                },
                legendLabelFormatter: function() {
                    var name = this.name;
                    var div = jQuery('<div>');
                    div.append(jQuery('<span>').attr('data-ellipsis', true).text(name));
                    return div.html();
                },
                xAxisFormat: self.LABEL_MAPPING[trend],
                maxZoom: -1
            });
            self.chart = new Highcharts.Chart(itilLineChart.options);
        },

        construct_pie: function(jsondata) {
            var itilPieChart = new pieChart({
                renderTo: 'chart_result',
                chartData: jsondata.data_series,
                legendDefined: 'true',
                isPDF: jsondata.is_pdf,
                title: jsondata.title,
                titleAlign: "left",
                titlexVal: -10,
                innerSize: "0",
                legendAlign: "right",
                legendLayout: "vertical",
                titleStyle: {
                    "font-size": "17px",
                    "font-weight": 400,
                    color: "#323232",
                    fill: "#323232"
                },
                legendVerticalAlign: "top",
                legendYValue: 70,
                symbolWidth: 12,
                legendXValue: jsondata.is_pdf? 100 : 0,
                legendMarginBottom: 10,
                legendMaxHeight: 260,
                legendUseHtml: true,
                margin: [10, 10, 10, 10],
                "plotOptions_center": ["50%", "50%"],
                legendLabelFormatter: function() {
                    var span = jQuery('<span>');
                    var name = this.name;
                    var div = jQuery('<div>');
                    if(!this.isPDF){
                        span = span.attr('data-ellipsis', true);
                    }
                    div.append(span.text(name));
                    div.append(jQuery('<span>').text(this.count));
                    return div.html();
                },
                "tooltip_formatter": function() {
                    return "<strong>" + this.point.name + "</strong>: " + (this.percentage).toFixed(1) + "% (" + this.point.count + " " + jsondata.tooltip + ")";
                },
                "plotOptions_series": {
                    shadow: false,
                    cursor: 'pointer',
                    point: {
                        events: {
                            legendItemClick: function(event) {
                                event.preventDefault();
                            }
                        }
                    },
                    marker: {
                        lineWidth: 1
                    },
                    states: {
                        hover: {
                            halo: false
                        }
                    }
                }
            });
            itilPieChart.pieChartGraph();
        },

        bindDateHandlers: function(jsondata) {
            var self = this;
            jQuery('.time-group button').click(function() {
                var trend = jQuery(this).data('trend');
                
                // for pdf export
                var existing_data = JSON.parse(jQuery('#pdf_data_hash').val());
                existing_data['default_trend'] = trend;
                jQuery('#pdf_data_hash').val(ItilUtil.protoJSONStringify(existing_data));

                jQuery('.time-group button').removeClass('active');
                jQuery(this).addClass("active");
                if (jsondata.chart_id == "line_chart_container"){
                    self.construct_line(jsondata);
                }
                else
                    self.getDataAndRedrawForBarChart(trend, true, self.chart, jsondata);
            });
        }
    };
    return {
        init: function(jsondata, trend) {
            switch (jsondata.chart_id) {
                case "horizontal_bar_container":
                case 'vertical_bar_container':
                    helper_obj.construct_bar(jsondata, trend);
                    break;
                case 'line_chart_container':
                    helper_obj.construct_line(jsondata, trend);
                    break;
                case 'pie_chart_container':
                    helper_obj.construct_pie(jsondata);
                    break;
            }
            helper_obj.bindDateHandlers(jsondata);
        },       
        cycleColumnRows: function(column_id,table){
            var parent_td_nodes = table.api().column(column_id).nodes().to$();
            var column_nodes = parent_td_nodes.find('.service_catalog_td');
            _.each(column_nodes, function(e,i){
              if(i%2==0)
                  jQuery(e).addClass('even');
              else
                  jQuery(e).addClass('odd');
            });
       }
    };
})();
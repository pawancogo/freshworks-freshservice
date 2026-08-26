var ItilCustomReport = {
	init: function(opts){
	   /* opts => chart_fields, selected_chart_fields, table_fields, selected_table_fields, action, selected_module */
	   this.settings = jQuery.extend({}, opts);
	   
	   //only if chart fields are visible
	   if(jQuery("#chart-fields:visible").length == 1){
	   	   this.setChartData(opts.chart_fields); 
		   this.attachOnChangeHandlers(); 	   //only if chart fields are visible
		   this.setDefaultChart(); 
		   this.setSelectedMetric(opts.selected_chart_fields);
		   this.attachChartFormScripts(); 
	   }	   
	   this.createTableFields(opts.table_fields, opts.selected_table_fields);
	   this.createTableGroupByFields(opts.table_group_by_fields,opts.selected_table_group_by_fields);
	   this.attachFieldsClickEvent();
	   this.moveSelectedFieldsTop();
	   this.settings.selected_table_fields.length > 0 && this.sortSelectedFieldsInSavedOrder();
	   this.attachFieldsFiltering();
	},

	setChartData : function(data){
	   this.chartType = data.chart_type_hash;
	   this.fieldType = data.field_type_hash;
	   this.axesOptions = data.axes_hash;
	   this.aggregates  = _.keys(data.aggregates);
	   this.metricsOptions 	= this.getMetricOptions();
	   this.groupbyOptions 	= this.getFieldOptions(this.fieldType["group_by"]);
	   this.attributesForGroupbyOption = data.attributes_for_groupby_option;
	   this.timelineOptions = this.getFieldOptions(this.fieldType["time_line"]);
	   this.groupbyWithTimeLine = this.getGroupByWithTimeLine();
	   this.countAggrOptions = data.count_aggr.length == 1 ? this.hashToArray(data.count_aggr[0]["elements"]) : this.getOptgroupFormat(data.count_aggr);
	   this.sumAggrOptions = data.sum_aggr.length == 1 ? this.hashToArray(data.sum_aggr[0]["elements"]) : this.getOptgroupFormat(data.sum_aggr);
	   this.avgAggrOptions = data.average_aggr.length == 1 ? this.hashToArray(data.average_aggr[0]["elements"]) : this.getOptgroupFormat(data.average_aggr);
   	   this.sr_item_fields = data.sr_item_fields ? data.sr_item_fields : [];
   	   this.sr_sumAggrOptions = data.sum_aggr ? this.hashToArray(this.removeAttributesFromData(data.sum_aggr, this.sr_item_fields)[0]["elements"]) : [];
       this.sr_avgAggrOptions = data.sum_aggr ? this.hashToArray(this.removeAttributesFromData(data.average_aggr, this.sr_item_fields)[0]["elements"]) : [];
	},

	removeAttributesFromData: function(options, sr_item_fields){
		options.each(function(field){ 
				for (var key in field.elements) {
			    	if(_.contains(sr_item_fields, key)){
			    		delete field.elements[key];
			    	}
				}
		});
		return options;
	},

   	setDefaultChart: function(){
   	   var pre_selected_chart = "vertical_bar"; // Setting default chart 
       jQuery("#chart_type").val(pre_selected_chart);
       jQuery("#"+pre_selected_chart).addClass("reports-icon-"+pre_selected_chart+"_selected");
       this.constructChartAxes(jQuery("#chart_axes"),pre_selected_chart);
   	},

   	setSelectedMetric : function(chart_hash){
		function searchHash(chart_hash,item){
			var result;
			jQuery.each(chart_hash,function(index,value){	  
			  jQuery.each(value,function(k,v){
			    if(k == item)
			      result = v
			  })
			})
			return result
		}
		if(chart_hash){
			jQuery("#chart_axes").html("")
			chartTypeTemp = { 1 : "vertical_bar", 2 : "horizontal_bar", 3 : "line_chart", 4 : "pie_chart"}
			selectedChartType = chartTypeTemp[searchHash(chart_hash,"chart_type")]
			jQuery("#vertical_bar").removeClass().addClass("reports-icon-vertical_bar cr_chart"); // Removing default selected vertical bar chart icon
			jQuery("#"+selectedChartType).addClass("reports-icon-"+selectedChartType+"_selected"); //Highlight the selected chart icon
			jQuery("#chart_type").val(selectedChartType); // Setting Chart type
			this.constructChartAxes(jQuery("#chart_axes"),selectedChartType) // Construct chart axes
			this.setAxis(searchHash(chart_hash,"x_axis")); // Setting x_axis
			this.setAxis(searchHash(chart_hash,"y_axis")); // Setting y_axis
			if(selectedChartType == "line_chart")
				this.setAxis(searchHash(chart_hash,"z_axis")); // Setting z_axis
			jQuery("#aggregate_on").change() // Triggering the event to set chart metrics val
		}
    },

    moveSelectedFieldsTop: function(){
    	jQuery('#add_fields_holder .line-item input').each(function(){
    		var ele = jQuery(this).parents('.line-item');
    		var child_id = ele.data('childid');
    		if(jQuery(this).is(':checked')){
    			if(child_id != undefined)
    			{
    				var suffix_text = jQuery('#add_fields_table [data-parentid ='+ child_id + ']').text();
    				var span = jQuery("<span>").text(suffix_text.toLowerCase().fs_capitalize());
    				jQuery(ele.find('label span')).append(span);
    			}
    			jQuery('#add_fields_selected').append(ele);
    		}
    	});
    },

    sortSelectedFieldsInSavedOrder: function() {
    	var self = this;		
		var selectedFieldsComparator = function(el1, el2) {

			var getName = function(el){ return jQuery(el).find('input').data('name'); };
			var getNameIndex = function(val){ return _.indexOf(_.pluck(self.settings.selected_table_fields, 'name'), val); };

			var a = getName(el1);
			var b = getName(el2);

			var aIndex = getNameIndex(a);
			var bIndex = getNameIndex(b);

			if (aIndex === bIndex) return 0;	// no change
			if (aIndex < bIndex)   return -1; 	// sort ascending
			if (aIndex > bIndex)   return 1;	// sort descending
		};
		var $selectedFields = jQuery('#add_fields_selected');
		var $sortedFields = $selectedFields.children().sort(selectedFieldsComparator);
        $selectedFields.append($sortedFields);
    },
    
    attachFieldsClickEvent : function(){
    	jQuery('#add_fields_holder .line-item input').live('click', function(){ 
    		var ele = jQuery(this).parents('.line-item');
    		var child_id = ele.data('childid');
			
			if((jQuery(this).is(':checked') && jQuery(this).parents("#add_fields_selected").length == 1) || 
				(!jQuery(this).is(":checked") && jQuery(this).parents("#add_fields_table").length == 1))
			{
				return;
			}
    		else if(jQuery(this).is(':checked')){ 
    			if(child_id != undefined)
    			{
    				var suffix_text = jQuery('#add_fields_table [data-parentid ='+ child_id + ']').text();
    				var capitalize_text = suffix_text.toLowerCase().fs_capitalize();
    				var span = jQuery("<span>").text(capitalize_text);
    				jQuery(ele.find('label span')).append(span);
    			}
    			jQuery('#add_fields_selected').append(ele);
    		}else{ 
    			jQuery(ele.find('span span')).remove();
    			if(child_id != undefined)
    			{
    				jQuery('#add_fields_table [data-childid ='+ child_id +']:last').after(ele);	
    			}
    			else{
    				var last_ele = jQuery("#add_fields_table .line-item.header-cls:first").prev();
    				if(last_ele.length != 0)
    					last_ele.after(ele);
    				else
    					jQuery('#add_fields_table').append(ele);
    			}
    				
    				
    		}
    	});
    },

    attachFieldsFiltering: function(){
    	jQuery('#add_fields_search input, #group_by_fields_search input').live("input", function(){
    		var term = jQuery(this).val();
    		var line_items = jQuery(this).parents('.dropdown-menu').find(".line-item");
    		jQuery(this).parents('.dropdown-menu').find('#no_row').remove();
    		line_items.each(function(index, item){
    			var item_text = jQuery(jQuery(item).find('label > span').contents()[0]).text();
    			if(item_text.toUpperCase().indexOf(term.toUpperCase()) >= 0)
    				jQuery(item).show();
    			else
    				jQuery(item).hide();
    		});
    		if(line_items.find(":visible").length == 0 && term != "")
    		{
    			var first_ele = jQuery(this).parents('.dropdown-menu').find(".line-item:first");
    			var div = jQuery('<div>').addClass("pl15").attr("id", "no_row").text("No matches found");
    			first_ele.before(div);
    		}
    	});
    },

	createTableFields : function(table_fields, selected_fields)
    {
      var self = this;
      var check_hash ={};
      selected_fields.each(function(item){
      	check_hash[item.name] = true;
      });
      jQuery('#add_fields_table, #add_fields_selected').empty();
      var module_type = jQuery("#c_report_module_type").val()
      var same_module = (this.settings.selected_module == module_type);
      table_fields.each(function(item)
      {
         var label = jQuery('<label>');
         new_div = jQuery('<div class="line-item"></div>');
         var span = jQuery('<span>', {title: item.label, text: item.label, "data-ellipsis": true});
         if(item.name != -1)
         {
         	if(item.ci_type_id != undefined)
         		new_div.attr('data-childid', item.ci_type_id);
        	var input_check = self.settings.action == "new" ? item.selected == true : (same_module ? check_hash[item.name] : item.selected == true );
         	jQuery("<input />",{type:'checkbox',value:ItilUtil.protoJSONStringify(item),checked:input_check,class:'table_col', 'data-name': item.name}).appendTo(label); 	
         }
         else{
         	new_div.addClass("header-cls");
         	if(item.ci_type_id != undefined)
         		new_div.attr('data-parentid', item.ci_type_id);
         }
         label.append(span);
         new_div.append(label);
         jQuery('#add_fields_table').append(new_div);
      }); 
      jQuery('#add_fields').click(function()
       {
         jQuery('#add_fields_holder').hide();
       });
    },

    createTableGroupByFields : function(table_fields, selected_group_by) {

      var self = this, grp_value = "", text = I18n.t('reports.none');
      jQuery('#group_by_fields_table').empty();

      table_fields.each(function(item, index)
      {
         var label = jQuery('<label>');
         var new_div = jQuery('<div class="line-item"></div>');
         var value = ItilUtil.protoJSONStringify(item);
         
         if(index == 0){
         	value = "";
         }

         if(!_.isEmpty(selected_group_by) && (selected_group_by.name == item.name)){
      		grp_value = ItilUtil.protoJSONStringify(item);
	      	text  = item.label;
      	}
         var span = jQuery('<span>', {title: item.label, text: item.label, "data-ellipsis": true, value: value});
         if(item.name == -1 && index != 0){
         	span.addClass("disabled");
         	new_div.addClass('header-cls');
         }
         label.append(span);
         new_div.append(label);
         jQuery('#group_by_fields_table').append(new_div);
         ItilUtil.handleEllipsis();
      }); 

      jQuery("#table_group_by").val(grp_value);
	  jQuery("#table_group_by_text").text(text); 
      
      jQuery('#group_by_fields_table .line-item span').die('click');
      jQuery('#group_by_fields_table .line-item span').live('click', function(){
      	 var val = jQuery(this).attr("value");
      	 jQuery("#table_group_by").val(val);
      	 jQuery("#table_group_by_text").text(jQuery(this).text());
      	 jQuery('#group_by_fields_holder').hide();	
      	 jQuery("#add_fields").click();
      });	

      jQuery('#group_by_fields_table .line-item').die('hover');
      jQuery('#group_by_fields_table .line-item').live('hover', function(){
      	 jQuery(this).siblings().removeClass('selected');
      });    
    },

    attachOnChangeHandlers: function(){
   	   var self = this;
   	   jQuery("#aggregate_on,#group_by,#group_by_attributes,#metric,#time_line").die("change");
	   jQuery("#aggregate_on,#group_by,#group_by_attributes,#metric,#time_line").live("change",function(index, item){
	   	function getGroupByHash(isLineChart){
			var groupByHash = { 
				"field_type" : self.fieldType["group_by"],
				"field_name" : jQuery("#group_by").val()
			}
			if(isLineChart) {
				var groupByAttributes = jQuery("#group_by_attributes").val();
				groupByHash["attributes"] = groupByAttributes;
			}
			return groupByHash;
		}

		function getMetricHash(){
			var selectedOption = jQuery("#metric").val(),
				axis_hash = {};

			if(jQuery.inArray(selectedOption, self.aggregates) != -1) // aggregate function
				{
					axis_hash["field_type"] = self.fieldType["aggregate"];
					axis_hash["field_name"] = jQuery("#aggregate_on").val();
					axis_hash["aggregate"] = jQuery("#metric").val(); 
				}
			else
				{
					axis_hash["field_type"] = self.fieldType["metric"];
					axis_hash["field_name"] = jQuery("#metric").val(); 
				}
			return axis_hash;
		}

		function getTimeLineHash(){
			return {"field_type": self.fieldType["time_line"] , "field_name" : jQuery("#time_line").val() }
		}

		var selectedChartType= jQuery("#chart_type").val(),
			axis_hash = []
		axis_hash.push({ "chart_type" : self.chartType[selectedChartType] })
		if(this.id=="metric"){
			selectedOption = jQuery(this).val();
			self.decideAggregate(selectedOption,selectedChartType);
		}

		switch(selectedChartType){
			case "vertical_bar":
					axis_hash.push({ "x_axis" : getGroupByHash() });
					axis_hash.push({ "y_axis" : getMetricHash() });
					break;
			case "horizontal_bar":
					axis_hash.push({ "x_axis" : getMetricHash() });
					axis_hash.push({ "y_axis" : getGroupByHash() });
					break;
			case "line_chart": 
					axis_hash.push({ "x_axis" : getTimeLineHash() })
					axis_hash.push({ "y_axis" : getMetricHash()   });
					axis_hash.push({ "z_axis" : getGroupByHash(true)  });
					break;
			case "pie_chart": 
					axis_hash.push({ "x_axis" : getGroupByHash() });
					axis_hash.push({ "y_axis" : getMetricHash() });
					break;
		}
		
		jQuery("#chart_metrics").val(axis_hash.fs_toJSON());
		if(jQuery('#group_by').val())
			self.constructSampleChart(selectedChartType);
	   });
	   
    },

	getMetricOptions : function(){
		var aggr = this.getFieldOptions(this.fieldType["aggregate"])
		var metrics = this.getFieldOptions(this.fieldType["metric"])
		return jQuery.merge(aggr,metrics)
	},

	getGroupByWithTimeLine : function(){
		var result_arr;
		var self = this;
		var groupby_obj = jQuery.grep(self.axesOptions, function(item){ return item.field_type == self.fieldType["group_by"]})[0];
		var timeline_obj = jQuery.grep(self.axesOptions, function(item){ return item.field_type == self.fieldType["time_line"]})[0];
		if(timeline_obj["fields"].length == 1 && groupby_obj["fields"].length == 1)
		{
			result_arr = jQuery.merge(jQuery.merge([], this.groupbyOptions), this.timelineOptions);
			return result_arr;
		}
		else
		{
			var timeline_fields = timeline_obj["fields"];
			result_arr = Object.create(groupby_obj);
			var name_arr = _.pluck(result_arr["fields"], "name");
			result_arr.fields.each(function(value_obj, index){
				timeline_fields.each(function(timeline_obj, subindex){
					if(timeline_obj.name == value_obj.name){
						value_obj.elements = jQuery.extend(value_obj.elements, timeline_obj.elements)
					}
					else if(!jQuery.inArray(timeline_obj.label, name_arr)){
						result_arr.fields.push(timeline_obj);
					}
				});
			});
			return self.getOptgroupFormat(result_arr.fields);
		}
	},

	getOptgroupFormat : function(fields){
		var self  = this;
		var arr = fields.map(function(fields_obj, index){
			return [fields_obj.label || "", self.hashToArray(fields_obj.elements)];
		});
		return arr;
	},

	getFieldOptions : function(choice){
		var fields=[], self = this, obj = {};
		var val_arr = jQuery.grep(self.axesOptions, function(item){ return item.field_type == choice});

		if(arguments[1] && (arguments[1] == 'linechart') && this.sr_item_fields){
			// only for ticket reports line charts remove service item from group and timeline options
			val_arr[0].fields = this.removeAttributesFromData(val_arr[0].fields, this.sr_item_fields);
		}

		if(val_arr[0].fields.length > 1){
			fields = self.getOptgroupFormat(val_arr[0]["fields"]);
		}
		else
		{
			fields = self.hashToArray(val_arr[0]["fields"][0]["elements"]);
		}
		return fields;
	},

	hashToArray : function(fields){
	    var array_set = [];
	    for (var key in fields) {
	        array_set.push([key,fields[key]]);
	    }
	   return array_set
	},

	getDataAndColor : function(obj){
		var data = [];
		var sample_val = Math.floor(Math.random() * (30)) + 10
		data.push(sample_val);
		obj["data"] = data;
	},

	getTimeData : function(){
		var series = [], obj = {}, color_arr = ["#f19b2b","#3999d9", "#66c38c", "#aa613b", "#434348"];
		for(var i = 0; i < 5; i++){
			var obj = {}, isFirstOrLastEle = false;
			obj["name"] = moment(Date.now() -  i * 24 * 3600 * 1000).format('DD.MMM');	
			obj["color"] = color_arr[i];
			this.getDataAndColor(obj);
			series.push(obj);
		}
		return series;
	},

	getLineChartSampleData : function(color_arr){
		var series = [], sel_arr = [];
		var sel_val = jQuery("#group_by").val();
		sel_arr = ItilCustomReport.attributesForGroupbyOption[sel_val].choices;
		sel_arr = sel_arr.filter(function(item, index){ 
			if(index < 5 && item[1] != "None")
				return true
		});
		jQuery(sel_arr).each(function(index, item){  
			var obj = {};
			obj.name = item[1];
			obj.data = [];
			obj.color = color_arr[index];
			for(var i = 0; i < 6; i++){
				var date_arr = []
				date_arr[0] = moment(Date.now() -  i * 24 * 3600 * 1000).valueOf();	
				date_arr[1] = Math.floor(Math.random() * 50);
				obj.data.push(date_arr);
			}
			series.push(obj);
		});
		return series;
	},

	constructSampleChart : function(chartType){
		var self = this, config;
		if(self.chart != undefined){
			self.chart.destroy();
		}
		var color_arr = ["#f19b2b","#3999d9", "#66c38c", "#aa613b", "#434348"];
		var selected_val = jQuery('#group_by').val();
		var val_arr = "";
		var series = [], xAxis_label = []; 
		if(self.attributesForGroupbyOption[selected_val])
			val_arr = self.attributesForGroupbyOption[selected_val]["choices"];
		var page_title = I18n.t('reports.sample_chart');
		xAxis_label.push(jQuery('#group_by option:selected').text());
		var yAxis_label = jQuery('#metric option:selected').text() + " " + jQuery('#aggregate_on option:selected').text();
		if(val_arr == ""){
			val_arr = [["Series 1", "Series 1"], ["Series 2", "Series 2"], ["Series 3", "Series 3"]];
		}
		switch(chartType){
			case "vertical_bar":
			case "horizontal_bar":
				var barType = 'column', legendX = 30, legendY = 30, pointPadding = 0.05;
				var margin = [50, 125, 60, 70];
				var condition = jQuery.grep(self.timelineOptions, function(n,i){ return n[0] == selected_val}).length == 1;
				if(jQuery.isArray(self.timelineOptions[0][1])){
					var option_arr = [].concat.apply([],self.timelineOptions.pluck(1));
					condition = jQuery.grep(option_arr, function(n,i){ return n[0] == selected_val}).length == 1;
				}
				if(condition){
					//timeline elements data
					series = this.getTimeData();
				}
				else{
					var total = val_arr.length;
					jQuery(val_arr).each(function(index, item){
					 if(index < 5)
					 {
					 	var obj = {}, isFirstOrLastEle = false;
					 	obj["name"] =  item[1];
					 	obj["color"] = color_arr[index];
					 	self.getDataAndColor(obj);
					 	series.push(obj);				 	
					 }
					 else{
					 	return false;
					 }
					});
				}
				if(chartType == "horizontal_bar"){
					var temp = xAxis_label;
					barType = 'bar',
					legendY = 50,
					legendX = 10,
					pointPadding = 0.2,
					margin = [50, 140, 70, 50];
				}
				config = new itilBarChart(
			    {
			        renderTo: 'chart_result_form',
			        chartData: series,
			        yAxis_label: yAxis_label,
			        xAxisLabel: xAxis_label,
			        titleStyle: {"font-size": "14px", color: "#505050", fill: "#505050", "font-weight": 500},
			       	xAxisStyle: {"font-size": "13px", fill: "#505050", color: "#505050", "font-weight": "normal"},
			        yAxisStyle: {"font-size": "13px", fill: "#505050", color: "#505050", "font-weight": "normal"},
			        chartType: barType,
			        isPDF: false,
			        margin: margin,
			        title: page_title,
			        titleAlign: 'center',
			        legendVerticalAlign: 'top',
			        legendItemWidth: 120,
			        legendX: legendX,
			        legendY: legendY,
			        symbolWidth: 12,
			        symbolRadius: 0, 
			        legendLabelFormatter: function(){
			              var name = this.name;
			              var div = jQuery('<div>');
			              div.append(jQuery('<span>').attr('data-ellipsis', true).text(name));
			              div.append(jQuery('<span>').text(this.yData[0]));
			              return div.html();
			        },
		        	"plotOptions_series" : {
			          shadow: false,
			          cursor: 'pointer',
			          pointWidth : 17,
			          pointPadding: pointPadding
		        	},
		        	marker: {
		              lineWidth: 1
		        	}
			     })
				 
			break;
			case "line_chart":
				config = new lineChart(
		        {
		             renderTo: 'chart_result_form',
		             height: 380,
		             chartData: this.getLineChartSampleData(color_arr),
		             backgroundColor: 'transparent',
		             yAxisTitle: yAxis_label,
		             title: page_title,
		             titleAlign: "center",
		             titleStyle: {
		              "font-size": "14px",
		              fill: "#505050",
		              color: "#505050",
		              "font-weight" : 500
		             },
		             legendAlign: "right",
		             legendLayout:"vertical",
		             legendVerticalAlign: "top",
		             legendMarginBottom: 10,
		             legendY: 40,
		             legendX: 10,
		             legendUseHtml: true,
		             legendLabelFormatter: function(){
			              var name = this.name;
			              var div = jQuery('<div>');
			              div.append(jQuery('<span>').attr('data-ellipsis', true).text(name));
			              return div.html();
			        },
		             markerEnabled: true,
		             margin: [50, 120, 30, 70],
		             xAxisStyle: {"font-size": "13px", fill: "#505050", color: "#505050", "font-weight": "normal"},
		             yAxisStyle: {"font-size": "13px", fill: "#505050", color: "#505050", "font-weight": "normal"}
		        });		        
			break;
			case "pie_chart":
				var temp = [];
				var length = (val_arr.length > 5) ? 5 : val_arr.length;
				jQuery(val_arr).each(function(index, item){
				 if(index < 5)
				 {
				 	var obj = {};
				 	var sum = function(arr){
						var total = 0;
						jQuery.each(arr,function(){
					    	total += this;
						});
						return total;
					};
					var val = Math.round(Math.random() * 100/length);
					var push_val = (val == 0)? 1: val;
					if(length == index+1)
						push_val  = 100 - sum(temp);
					obj["y"] = push_val;
					obj["count"] = push_val;
				 	obj["name"] =  item[1];
				 	obj["color"] = color_arr[index];
				 	temp.push(push_val);
				 	series.push(obj);
				 }
				 else{
				 	return false;
				 }
				});

				config = new pieChart(
		        {
		        renderTo:'chart_result_form',
		        chartData: series,
		        legendDefined: 'true',
		        title: page_title,
		        titleAlign: "center",
		        innerSize: "0",
		        legendAlign: "right",
		        legendLayout:"vertical",
		        backgroundColor: 'transparent',
		        titleStyle: {
		            "font-size": "14px",
		            color: "#505050",
		            fill: "#505050",
		            "font-weight" : 500
		        },
		        piechartSize: "85%",
		        legendVerticalAlign: "top",
		        legendXValue: 175,
		        legendYValue: 50,
		        symbolWidth: 12,
		        legendMaxHeight: 150,
		        legendUseHtml: true,
		        legendLabelFormatter: function(){
		              var name = this.name;
		              var div = jQuery('<div>');
		              div.append(jQuery('<span>').attr('data-ellipsis', true).text(name));
		              div.append(jQuery('<span>').text(this.count));
		              return div.html();
			    },
		        margin: [20,10,10,10],
		        "tooltip_formatter" : function() {
	              return "<strong>" + this.point.name + "</strong>: " +  (this.percentage).toFixed(1) + "% ("+this.point.count+" changes)";
	        	},
		        "plotOptions_series": {
		              shadow: false,
		              cursor: 'pointer',
		              point: {
		                events: {
		                    legendItemClick: function (event) {
		                         event.preventDefault();
		                    }
		                }
		              },
		              marker: {
		                  lineWidth: 1
		              },
		              states: {
		                  hover:{
		                    halo: false
		                  }
		              }
		         },
		         "plotOptions_center": ["50%", "50%"]
		        });
			break;
		}
		self.chart = new Highcharts.Chart(config.options);
		setTimeout(function(){
			ItilUtil.handleEllipsis();	
		}, 2000);
		
	},

	constructChartAxes : function(parentDom,chartType){
		var self = this;
		switch(chartType){
			case "vertical_bar":
				this.constructDropdown(parentDom,"X - Axis","group_by", self.groupbyWithTimeLine)
				this.constructDropdown(parentDom,"Y - Axis","metric", self.metricsOptions)
				this.constructSampleChart(chartType);
				break;
			case "horizontal_bar":
				this.constructDropdown(parentDom,"X - Axis","metric", self.metricsOptions)
				this.constructDropdown(parentDom,"Y - Axis","group_by", self.groupbyWithTimeLine)
				this.constructSampleChart(chartType);
				break;
			case "line_chart":
				this.constructDropdown(parentDom,"Y - Axis","metric", self.metricsOptions)
				if(this.sr_item_fields.length){
					// only for ticket reports line charts remove service item options
					var groupAttr = this.getFieldOptions(this.fieldType["group_by"],'linechart')
					var timelineAttr = this.getFieldOptions(this.fieldType["time_line"], 'linechart')
					this.constructDropdown(parentDom,"Group By","group_by", groupAttr)
					this.constructDropdown(parentDom,"X - Axis","time_line", timelineAttr)
				}else{
					this.constructDropdown(parentDom,"Group By","group_by", self.groupbyOptions)
					this.constructDropdown(parentDom,"X - Axis","time_line", self.timelineOptions)	
				}

				break;
			case "pie_chart":
				this.constructDropdown(parentDom,"Wedges","group_by", self.groupbyOptions)
				this.constructDropdown(parentDom,"Values","metric", self.metricsOptions)
				break;
		}
	},

	constructDropdown : function(parentDom,axisLabel,selectId,options){
		var axis;
		var label = jQuery("<div>").append(FactoryUI.label(axisLabel)).addClass("axis_component")
		if(jQuery.isArray(options[0][1]))
			axis = FactoryUI.optgroup(options, "", "select2 axis_select").attr('id', selectId);
		else	
			axis = jQuery("<select>").attr('id',selectId).addClass("select2 axis_select")
		parentDom.append(label);
		parentDom.append(jQuery("<div>").append(axis));
		if(!jQuery.isArray(options[0][1]))
			this.populateDropdown(selectId,options);
		jQuery("#metric").change();
	},

	constructMultiselect : function(parentDom,axisLabel,selectId,options){
		var label = jQuery("<div>").append(FactoryUI.label(axisLabel)).addClass("axis_component")
		var axis = jQuery("<select>").attr('id',selectId)
						.addClass("select2 filter_item required")
						.attr("multiple","multiple")
						.attr("placeholder","Select an option")
		parentDom.append(label);
		parentDom.append(jQuery("<div>").append(axis));
		this.populateDropdown(selectId,options, false);
		jQuery("#group_by_attributes").change();
	},

 	populateDropdown : function(axis_id, metrices, firstOptionSelected){
	   var axis = jQuery('#' + axis_id);
	   metrices.each(function(metric,index){
	  	 if(index == 0 && firstOptionSelected)
	  	 	axis.append(new Option(metric[1],metric[0],true,true));
	  	 else
	        axis.append(new Option(metric[1],metric[0]));
	   });
    },

   // Constructing aggregate on axis
   constructAggregateDropdown : function(options,selectId){
   		var axis;
	   	if(jQuery.isArray(options[0][1])){
	   		axis = FactoryUI.optgroup(options, "", "select2 axis_select aggregate_axis").attr('id', selectId);
	   		jQuery("#metric").parent().append(axis);
	   	}
	   	else{
	   		axis = jQuery("<select>").attr('id',selectId).addClass("select2 axis_select aggregate_axis");
	   		jQuery("#metric").parent().append(axis);
	  		this.populateDropdown(selectId,options);
	   	}
   },

   decideAggregate : function(selectedAggregate){
   		var self = this;
	  	jQuery("#aggregate_on").select2('destroy');
		jQuery("#aggregate_on").remove();

		if(jQuery.inArray(selectedAggregate, self.aggregates) != -1){
			// only for ticket reports line charts
			if(arguments[1] && (arguments[1] == 'line_chart') && this.sr_item_fields.length != 0){
				this.aggregateDropdownOptionChooser(selectedAggregate, self.sr_avgAggrOptions, self.sr_sumAggrOptions, self.countAggrOptions);
			}else{
				this.aggregateDropdownOptionChooser(selectedAggregate, self.avgAggrOptions, self.sumAggrOptions, self.countAggrOptions);
			}
		} //End of aggregate check
   },

   aggregateDropdownOptionChooser: function(selectedAggregate,avgAggrOptions,sumAggrOptions,countAggrOptions){
		switch(selectedAggregate){
			case "avg": this.constructAggregateDropdown(avgAggrOptions,"aggregate_on"); break;
			case "sum": this.constructAggregateDropdown(sumAggrOptions,"aggregate_on"); break;
			case "count": this.constructAggregateDropdown(countAggrOptions,"aggregate_on"); break;
		}
   },

   setAxis : function(axis_data){   	
		switch(axis_data.field_type){
			case 1: //Aggregate
				jQuery("#metric").val(axis_data.aggregate)
				this.decideAggregate(axis_data.aggregate)
				jQuery("#aggregate_on").val(axis_data.field_name)
				break;
			case 2: //Group By
				jQuery("#group_by").val(axis_data.field_name)
				jQuery("#group_by").change()
				jQuery("#group_by_attributes").val(axis_data.attributes)
				break;
			case 3: //Metric
				jQuery("#metric").val(axis_data.field_name)
				break;
			case 4: // Time line
				jQuery("#time_line").val(axis_data.field_name)
				break;
		}
   },

   attachDataTableForForm : function(config_obj){
   		 jQuery('#module_report_table th').each(function(index, item){
		          jQuery(item).data('column', index);
		 });

   		 var config_opts = {
   		 	paging: false,
	        ordering:false,
	        searching:false,
	        info:false,
	        scrollX: "100%",
	        headerCallback: function(nHead, aData, iStart, iEnd, aiDisplay){
	        	var events = jQuery._data(jQuery(nHead).find('th span.ficon-cross')[0],'events');
	        	if( !events ){
	        		jQuery(nHead).find('th').each(function(index, item){ 
	                jQuery(jQuery(item).find('span.ficon-cross')).on('click', function(){ 
	                  var self = this;
	                  var col_number = jQuery(this).parents('th').data("column");                    
	                  table.fnSetColumnVis(col_number, false, true);

	                   //To update addfields table
	                  jQuery('#add_fields_selected .line-item').each(function(index, item){
	                        if(jQuery(jQuery(item).find('label > span').contents()[0]).text() == jQuery(self).prev().text()){
	                            jQuery(item).find('input').click().attr("checked", false);
	                        }                  
	                  });
	                });
	            });
	        	}
	        },
	        fnRowCallback: function( nRow, aData, iDisplayIndex, iDisplayIndexFull ) {
	        	// alternative column coloring when service request is present
			      if(service_item_present == 'true'){
	        		jQuery(nRow).find('> td').each(function(i,e){
	        			if(i%2==0){
	        				jQuery(e).css({
	        					 'background' : '#F8F8F9',
                  	 'border-bottom' : '1px solid #E0E3E8'
	        				});
	        			}else{
	        				jQuery(e).css({
	        					 'background' : '#fff',
                 		 'border-bottom' : '1px solid #E0E3E8'
	        				});
	        			}
	        		});
        		}
	        }
   		 };

	    var table = jQuery('#module_report_table').dataTableLatest(config_opts); 
	    if(table.length != 0 && jQuery('html').attr('dir') != "rtl" && jQuery.fn.dataTable)
	    {
	      var table_fixedCol = new jQuery.fn.dataTable.FixedColumns(table, config_obj);
	    }
	    ItilUtil.handleEllipsis();

	    return table;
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
   },

   handleAddFieldsIcon: function(url, report_id, trigger_add_field, ci_input, ticket_type_input){
   		var self = this;
	    jQuery("#add_fields").live('click',function(){
	    	var ci_filter = jQuery('[name="ci_data"]').val() || ci_input.fs_toJSON();
	    	var ticket_type_filter = jQuery('[name="ticket_type_data"]').val() || ticket_type_input.fs_toJSON();
    
   			var data = { 
          		module_id : jQuery("#c_report_module_type").val(),
          		field_list : self.getAddFieldsVal(),
            	id : report_id,
            	table_group_by: jQuery('#table_group_by').val()
	    	};
		    //CMDB page
		    if(jQuery('#ciDOM').length == 1){
		    	data['ci_filter'] = ci_filter;
		    }

		    if(jQuery('#ticketDOM').length == 1){
		    	data['ticket_type_filter'] = ticket_type_filter;
		    }

		    jQuery.ajax({
	              url: url,
	              data: data,
	              beforeSend:function(){
	                  jQuery("#prefetch").html("");
	                  loading_box("#prefetch");
	              },
	              type:'POST',
	              success:function(data){
	                jQuery("#prefetch").html(data);
	            }
		    });
	    });

	    if(trigger_add_field)
   			jQuery('#add_fields').click();


		jQuery('#add_fields_btn').one('click', function(){
		      ItilUtil.handleEllipsis();
		});
		jQuery('#add_fields_holder, #group_by_fields_search input').live('click', function(event){
			event.stopPropagation();
		});	

		//For clearing results
 		jQuery('#add_fields_btn, #group_by_fields_btn').click(function(){
 			var input =  jQuery(this).parent().find('.select2-input').val("");
 			input.val("").trigger("input");
 			setTimeout(function(){
 				input.focus();
 			}, 100);
 		});

		jQuery('#group_by_fields_btn').click(function(){
			var selected_txt = jQuery('#table_group_by_text').text();				
			jQuery("#group_by_fields_table .line-item").removeClass('selected');
			jQuery('#group_by_fields_table .line-item').each(function(index, item){
				if(jQuery(item).find('span').text() == selected_txt)
				{
					jQuery(this).addClass('selected');
				}
			});
		});
   },

   getAddFieldsVal: function(){
   	  var attributes = jQuery('#add_fields_selected input[type="checkbox"]:checked');
      var report_fields = [];
      attributes.each(function(index,item){
          var value =  JSON.parse(item.value)
          if(value.nested_fields){
            value.nested_fields = JSON.parse(value.nested_fields)
          }
          delete value.selected // Removing 'selected' key from hash
          report_fields.push(value);
      });
      return report_fields.fs_toJSON();
   },

   invokeReportFormScripts: function(url, report_id, trigger_add_field, ci_input, ticket_type_input){
	  var self = this;
	  this.handleAddFieldsIcon(url, report_id, trigger_add_field, ci_input, ticket_type_input);
	  //Submit form action
	  jQuery('#save_and_run').live('click',function(){
	     jQuery('#cr_form').submit();
	  });
	  jQuery('#cr_form').submit(function(e){
	      //For selected fields
	      jQuery('[name="fields"]').remove();
	      var fields= jQuery('<input name="fields" type="hidden" />');
	      var trim_val = jQuery('#c_report_name').val();
	      fields.val(self.getAddFieldsVal());
	      jQuery('#c_report_name').val(trim_val.trim());
	      jQuery('#cr_form').append(fields);
	  }); 
	  

	  function handle_error_placement(element,error,rtl){
		if(rtl){
			if(element.hasClass('customTimerPeriod')){
				error.css({ "margin-right" : element.parents('fieldset').width() - element.position().left-element.width()-15 });
			}else if(element.hasClass("autocomplete_dropdown")){
				error.css({ "margin-right" : element.parents('fieldset').width() - (element.prev().position().left+element.prev().width())});
			}
		}else{
			if(element.hasClass('customTimerPeriod')){
				error.css({ "margin-left" :  element.position().left+15 });
			}else{
		  		var ele_os_left = element.prev().offset().left;
				var first_os_left = element.parents('fieldset').offset().left;
				var margin_value = ele_os_left-first_os_left;
				error.css({ "margin-left" : margin_value});
			}
		}
		error.insertAfter(element.parents('.controls'));
	  }

	  jQuery('#cr_form').data("validator").settings.errorPlacement = function(error, element){
	  		var rtl = jQuery('html').attr('dir') == "rtl";
      		if(element.hasClass("autocomplete_dropdown") || element.hasClass("customTimerPeriod")){
      			handle_error_placement(element,error,rtl);
      		}else{
        		error.insertAfter(element);
        	}
      }
      
	  jQuery('#save_as_report_name').live('keydown', function(e){
		  	if(e.keyCode == 13)
		  	{
		  		event.preventDefault(); 
		  		jQuery('#itil-report-save-dialog-submit').click();
		  	}
	  });

	  var group_fields = jQuery('#add_fields_list_wrapper input:checkbox');
	  if(group_fields.filter(':checked').length >= 30){
	  	group_fields.slice(30, group_fields.length).prop({'checked':false,'disabled':true});
	  	jQuery("#add_fields").trigger('click');
	  }	
	  
      jQuery("#add_fields_list_wrapper input:checkbox").on('change', function(){
	      if(group_fields.filter(':checked').length >= 30){

	        group_fields.filter(':not(:checked)').prop('disabled',true);
	      }else{
	      	group_fields.filter(':not(:checked)').prop('disabled',false);
	      }
      });

	  //Form Submit invocation for 'update and run' AND 'save as'
	  jQuery("#update_and_run_report, #itil-report-save-dialog-submit").live("click",function(e){
	    var form = jQuery('#cr_form');
	    var report_action= jQuery('<input name="report_action" type="hidden" />');
	    if(this.id =='itil-report-save-dialog-submit'){      
	         if(!jQuery('#save_as_form').valid())
	            return false;
	         if(!form.valid())
	         {
	            jQuery('#itil-report-save-dialog-cancel').click();
	            return false;
	         }
	         else{
	         	jQuery(this).attr('disabled', true);
	         }
	         report_action.val('save_as_new');
	         var clone_report_name= jQuery('<input name="clone_report_name" type="hidden" />');
	         clone_report_name.val(jQuery('#save_as_report_name').val().trim());
	         form.append(clone_report_name);
	    } 
	    else{
	        report_action.val('update');
	    }

	    form.append(report_action);
	    form.submit();
	  });  
   },

   attachChartFormScripts : function(){
   	jQuery("#vertical_bar, #horizontal_bar, #line_chart, #pie_chart").die("click");
   	jQuery("#vertical_bar, #horizontal_bar, #line_chart, #pie_chart").live('click', function(){
        var self = this;
        jQuery("#vertical_bar").removeClass().addClass("reports-icon-vertical_bar cr_chart"); // Removing default selected option
        prevSelectedChart = jQuery("#chart_type").val();
        jQuery("#"+prevSelectedChart).removeClass("reports-icon-"+prevSelectedChart+"_selected");
        jQuery("#"+this.id).addClass("reports-icon-"+this.id+"_selected"); // Removing the selected chart icon in edit page
        jQuery("#chart_type").val(this.id) ; // Setting the chosen chart type
        jQuery("#chart_axes").html(""); // Refreshing the axes
        jQuery("#chart_metrics").val("");  // Resetting the chart metrics hidden field
        jQuery('.boxchart .loading-box').show();
        jQuery('.boxchart>div').hide();
        setTimeout(function(){
           jQuery('.boxchart .loading-box').hide();
           ItilCustomReport.constructChartAxes(jQuery("#chart_axes"),self.id);           
           jQuery('.boxchart .spinner').remove();           
           jQuery('.boxchart>div').show();
        }, 400);
    });
   }
};
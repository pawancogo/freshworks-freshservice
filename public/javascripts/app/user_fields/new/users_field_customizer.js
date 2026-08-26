// General HTML Structure Returned : 
// <main_element_type class= 'parent_div_class'>
// 	<div class="label_parent_class">
// 		<label class="label_class">
// 			Label
// 		</label>
// 	</div>
// 	<div class="element_parent_class">
// 		<div class="element_class">
//			Element
// 		</div >
// 	</div>
// </main_element_type>

var users_generic_form_builder = {
	initialize_fields : function(field, options, val){
		this.custom_field_options   = options;
		this.parent_div_class       = options.parent_div_class 	 || "" ;
		this.label_class            = options.label_class 		 || "" ;
		this.label_parent_class     = options.label_parent_class || "control-label" ;
		this.element_class          = options.element_class 	 || "" ;
		this.element_parent_class   = options.element_parent_class || "control-element" ;
		this.child_dropdown_class   = options.child_dropdown_class || "child_dropdown";
		this.container              = jQuery(options.container)  || jQuery("body");
		this.options_wrapper        = options.options_wrapper    || false;                                                                                                                         // Related to Service Catalog
		this.drag_drop_field        = options.drag_drop_field    || false;                                                                                                                         // Related to Service Catalog
		this.replace_container      = options.replace_container  || false;                                                                                                                         // Whether to replace the existing container or populate the existing container
		this.disabled               = !options.enabled 			 || false;
		this.ignore_required        = options.ignore_required    || false;                                                                                                                         // Should Required Check be skipped or not
		this.placeholder            = field.placeholder ? unescapeHtml(field.placeholder) : "";
		this.selected_choice        = options.selected_choice 	|| false;                                                                                                                           // For populating Nested Fields
		this.parent_field           = options.parent_field 		|| "";                                                                                                                                // For populating Nested Fields
		this.return_element         = options.return_element 	|| false;                                                                                                                            // Return the element
		this.level                  = options.level || 1;                                                                                                                                          // For future use for nested / sectional fields. Use 1 as default.
		this.main_element_type      = options.main_element_type || "div";
		this.dropdown_blank         = options.dropdown_blank 	|| false;
		this.send_autocomplete_call = options.send_autocomplete_call || false;
		this.name                   = field.name;
		value_mapping               = val;
		this.id_value_mapping       = options.id_value_mapping || false;
		field_value                 = this.id_value_mapping ? (value_mapping[field.id] || "") : (value_mapping[this.name] || "");
		this.catalog_id             = options.catalog_id || false;                                                                                                                                 // Related to Service Catalog
		this.requested_item_edit    = options.requested_item_edit || false;                                                                                                                        // Related to Service Catalog
		this.custom                 = field.custom;                                                                                                                                                // Is custom field or default field
		this.editable               = (field.editable === undefined) ? true : field.editable;
		this.isFreshIdFields        = field.field_options.freshid_field;
		this.deleteWrapper          = "<div class='delete_wrapper options-wrapper tooltip delete-field options' title=" + I18n.t('js_translations.delete') +" ><i class='icon-trash'></i></div>";

		if(this.catalog_id){
			this.name = "requested_item_values[" + this.catalog_id + "][requested_item_value_attributes][" + this.name + "]";
		}
		if(this.requested_item_edit){
			this.name = "catalog_requested_item[requested_item_value_attributes["+this.name+"]]";
		}
		this.element_id = field.id || "";
		if(options.preview){
			this.element_id += "_preview";
		}
		
		if(this.required){
			this.element_class += " required ";
		}
	},

	init_cf: function(feed_json, field_type_list, options, val){
		this.initialize_fields(feed_json,options,val);
		    this.field_type_list    = field_type_list;
		var construct_input_options = {
			"custom_text"        : { class_name : "text"     , input_type : "text"     },
			"custom_email"       : { class_name : "text"     , input_type : "email"    },
			"custom_paragraph"   : { class_name : "paragraph", input_type : "textarea" },
			"custom_big_number"  : {	class_name : "number"   , input_type : "text"	  },
			"custom_decimal"     : { class_name : "decimal"  , input_type : "text" 	  },
			"custom_checkbox"    : { class_name : "checkbox" , input_type : "checkbox" },
			"custom_decimal"     : { class_name : "decimal"  , input_type : "text" 	  },
			"custom_phone_number": { class_name : "phone_number" , input_type : "number" },
			"custom_date_time"   : { class_name : "date_time" , input_type : "date" },
			"custom_date"        : { class_name : "date" , input_type : "date" },
			"custom_number"      : { class_name : "number" , input_type : "number" },
			"custom_attachment"  : { class_name : "attachment" , input_type : "file" },
			"custom_url"         : { class_name : "url" , input_type : "url" },
			"custom_url_set"     : { class_name : "url_set" , input_type : "url" },
			"custom_decimal"     : { class_name : "decimal" , input_type : "number" }

		};
		var field_type;
		if (feed_json.type >= 1000) {
			field_type = field_type_list[feed_json.type];
		} else {
			field_type = feed_json.custom_dom_type;
		}
		switch(field_type){
			case "custom_dropdown": 
				this.construct_dropdown_field(feed_json);
				break;
			case "dropdown": 
				this.construct_dropdown_field(feed_json);
				break;
			case "custom_auto_complete": 
				if(options.send_autocomplete_call)				
					this.construct_auto_complete(feed_json);
				else
					this.construct_dropdown_field(feed_json);
				break;
			case "custom_date_time": 
				this.construct_date_time_field(feed_json,val);
				break;
			default:   // custom_text, custom_email, custom_paragraph, custom_big_number, custom_decimal, custom_checkbox
				this.construct_input_field(feed_json,construct_input_options[field_type]);
				break;
		}
		if(this.return_element)
			return parent_div;
	},
	set_parent_div: function(){
		if(this.replace_container){
			jQuery(this.container).empty();
			parent_div = jQuery(this.container);
		}
		else{
			parent_div = jQuery("<"+this.main_element_type+" />");
		}
		var parentDivClass  = this.editable ? 'custom-field' : 'default-field';
		    parentDivClass += this.isFreshIdFields ? ' freshid-field' : '';
		parent_div.addClass(this.parent_div_class).addClass(parentDivClass);
	},
	construct_label: function(feed_json){
		label_ele = jQuery("<label />").addClass(this.label_class).text(ItilUtil.unEscapeSpecialChars(feed_json.name === 'email' ? I18n.t("js_translations.secondary_emails") : feed_json.label ));
		label_ele.attr("for", feed_json.id);
		if(this.show_required_star){
			label_ele.append("<sup class='required_star'>*</sup>");
		}
		label_parent = jQuery("<div />").addClass(this.label_parent_class);
	},
	add_drag_information: function(feed_json){
		if(this.drag_drop_field){
			new_json = jQuery.extend(true,{}, feed_json);
			parent_div.data("raw", new_json);
       		parent_div.data("drag_info", ItilUtil.unEscapeSpecialChars(feed_json.label));
		}
	},
	set_element_id: function(element){
		if(this.element_id){
			element.attr("id",this.element_id);
		}
	},
	construct_input_field: function(feed_json,construct_options){
		class_name = construct_options.class_name;
		input_type = construct_options.input_type;
		this.parent_div_class += " " + class_name;
		this.set_parent_div();
		this.construct_label(feed_json);
		
		var element = null;
		switch(input_type) {
			case "textarea": 
				element = jQuery("<textarea autocomplete='off'/>");
				rows    = 5;
				element.attr("rows", rows);
				break;
			case "checkbox": element = jQuery("<input type='checkbox'/>"); break;
			case "email"   : element = jQuery("<input type='email'autocomplete='off'/>"); break;
			case "url"     : element = jQuery("<input type='url' autocomplete='off' />").addClass(class_name); break;
			case "number"  : element = jQuery("<input type='number' autocomplete='off' />").addClass(class_name); break;
			     default   : 
				element = jQuery("<input type='text' autocomplete='off'/>").addClass(class_name);
		}
		this.addTooltip(element);
		element.addClass(this.element_class);

		if(input_type !== "checkbox"){
			element.val(field_value);
			element.attr("placeholder",this.placeholder);
		}
		else {
			field_value = !!field_value;
			element.prop("checked",field_value);
		}
		
		element.attr("name",this.name);
		this.set_element_id(element);
		if(this.disabled){
			element.attr("disabled",true);
		}
		element_parent = jQuery("<div />").addClass(this.element_parent_class);
		element_parent.append(element);
		label_parent.append(label_ele);
		
		if(input_type !== "checkbox"){
			parent_div.append(label_parent);
			if(this.options_wrapper && this.editable){
				parent_div.append(this.deleteWrapper);
			}
			parent_div.append(element_parent);
		}
		else{
			parent_div.append(element_parent);
			parent_div.append(label_parent);
			if(this.options_wrapper && this.editable){
				parent_div.append(this.deleteWrapper);
			}
		}
		this.add_drag_information(feed_json);
		if(!this.replace_container)
			parent_div.appendTo(this.container);

	},
	construct_date_time_field: function(feed_json,date_time_val){
		this.parent_div_class += " date ";
		this.set_parent_div();
		this.construct_label(feed_json);
		feed_json.field_options.date_only = 'true';
		date_time_box = jQuery("<div class='date_time_box' />");
		this.placeholder = getDateFormat("datetime_placeholder").toUpperCase();
		element = jQuery("<input type='text' class='datepair date' size='30' placeholder='"+this.placeholder+"' />");
		this.addTooltip(element);
		var time_element;
		if(this.catalog_id){
			this.name = "requested_item_values[" + this.catalog_id + "][requested_item_value_attributes][" + feed_json.name + "_date]";
			element.attr("name",this.name);
		}
		else if(this.requested_item_edit){
			this.name = "catalog_requested_item[requested_item_value_attributes["+ feed_json.name +"_date]]";
			element.attr("name",this.name);
		}
		else{
			element.attr("name",this.name+"_date");
		}
		this.set_element_id(element);
		if(feed_json.field_options.date_only !== "true"){
			time_element = jQuery("<input type='text' class='datepair time ui-timepicker-input' size='30' placeholder='HH:MM' />");
			if(this.element_id){
				time_element.attr("id",this.element_id+"_time");
			}
		}
		else{
			date_time_box.addClass("time_removed");
			time_element = jQuery("<input type='hidden' class='datepair time ui-timepicker-input' size='30' placeholder='HH:MM' />");
		}
		if(this.catalog_id){
			this.name = "requested_item_values[" + this.catalog_id + "][requested_item_value_attributes][" + feed_json.name + "_time]";
			time_element.attr("name",this.name);
		}
		else if(this.requested_item_edit){
			this.name = "catalog_requested_item[requested_item_value_attributes["+ feed_json.name +"_time]]";
			time_element.attr("name",this.name);
		}
		else{
			time_element.attr("name",this.name+"_time");
		}
		if(this.required){
			element.addClass("required");
			time_element.addClass("required");
		}
		if(this.disabled){
			element.attr("disabled",true);
			time_element.attr("disabled",true);
		}
		if(this.id_value_mapping){
			element.val(date_time_val[feed_json.id]);
			time_element.val(date_time_val[feed_json.id+"_time"]);	
		}
		else{
			element.val(date_time_val[feed_json.name+"_date"]);
			time_element.val(date_time_val[feed_json.name+"_time"]);
		}
		element.appendTo(date_time_box);
		date_time_box.append(time_element);
		label_parent.append(label_ele);
		parent_div.append(label_parent);
		if(this.options_wrapper && this.editable){
			parent_div.append(this.deleteWrapper);
		}
		parent_div.append(date_time_box);
		this.add_drag_information(feed_json);
		if(!this.replace_container)
			parent_div.appendTo(this.container);
	},

	construct_auto_complete : function(feed_json){		
		this.parent_div_class += " autocomplete_dropdown";
		this.set_parent_div();
		this.construct_label(feed_json);
		element = jQuery("<input type='text' autocomplete='off' class='autocomplete_dropdown'/>").addClass(this.element_class);
		element.attr('placeholder', feed_json.placeholder);
		this.set_element_id(element);		
		element.attr("name", this.name);
		element_parent = jQuery("<div />").addClass(this.element_parent_class);
		element_parent.append(element);
		this.addTooltip(element_parent);
		label_parent.append(label_ele);	
		parent_div.append(label_parent);
		parent_div.append(element_parent);			
		parent_div.appendTo(this.container);	
		jQuery(element).val(field_value);	
		if(this.disabled){
			element.attr("disabled",true);
		}										
		jQuery(element)
			.data({'url': feed_json.link, 'placeholder': feed_json.placeholder })
			.select2({
				placeholder : feed_json.placeholder || "",
				minimumInputLength: 2,
				ajax : {
					url : feed_json.link,
					type: 'GET',
					data: function (term) {
						return {
							q: term,   // search term
						};
					},
					results: function(data){
						//Response from server should be in the format: {results : [{id: "1", text: "test"},{id: "2", text: "test21"}]}
						return {results : data.results};
					}
				}
			});

		// jQuery(element).select2("val",field_value || "")		
		jQuery(parent_div).find('.select2-chosen').text(field_value);
	},

	construct_dropdown_field: function(feed_json, is_autocomplete){
		// regex_validity = feed_json.regex;
		this.parent_div_class += " dropdown ";
		this.set_parent_div();
		this.construct_label(feed_json);
		var element = jQuery("<select class='select2'/>").addClass(this.element_class);
		element.attr("name",this.name);
		this.set_element_id(element);
		var choices = feed_json.admin_choices || [];
		
		if( (feed_json.field_options != null? feed_json.field_options.dependent: 'false') === "true"){
            parent_div.addClass('nested_field');
            element.addClass('nested_field');
			if(this.selected_choice){
				choices = [];
				var choice_ids = this.selected_choice.dependent_ids.choice;
				jQuery.each(feed_json.choices,function(index,choice){
					if(jQuery.inArray(choice.id,choice_ids) !== -1){
						choices.push(choice);
					}
				});
			}
			if(!choices.length && this.level > 1){
				jQuery(this.parent_field).siblings(".dropdown").remove();
				return  //Do not show 3rd nested field (or above in future) when there are no options to show
			}
		}
		if(this.dropdown_blank){
			element.append("<option value=''> ... </option>");
		}
		var choiceVal;
		jQuery.each(choices,function(index,choice){
			choiceVal = feed_json.editable? choice.value : choice.name;
			element.append("<option value='"+choice.value+"' id='"+choice.id +"'>"+ choiceVal +"</option>")
		});
		if(this.disabled){
			element.attr("disabled",true);
		}
		if(this.placeholder && !this.dropdown_blank) {
            element.append("<option value='' class='placeholder'>" + this.placeholder + "</option>");
		}
		element_parent = jQuery("<div />").addClass(this.element_parent_class);
		if(this.catalog_id){ //Handling for nested fields in chatbot
			element_parent.data("catalog_id",this.catalog_id);
		}
		element_parent.append(element);
		
		// 'custom_auto_complete' field : Skip dropdown validation in the modal and show info icon since
		// 'Choices in this dropdown will be prefilled by the system while appearing in the portal'
        if(this.field_type_list[feed_json.type] === "custom_auto_complete") {
            // do the rel livequery handling externally
            element_parent.find('select').after("<a class='icon-info' rel='system-data-prefill-popover' data-field-name='" + feed_json.name + "'></a>");
		}

		label_parent.append(label_ele);
		parent_div.append(label_parent);
		if(this.options_wrapper && this.editable){
			parent_div.append(this.deleteWrapper);
		}
		parent_div.append(element_parent);
		this.addTooltip(element_parent);
		this.add_drag_information(feed_json);
		if(this.selected_choice){
			jQuery(this.parent_field).siblings(".dropdown").remove();
			parent_div.addClass("level_"+this.level);
			parent_div.addClass(this.child_dropdown_class);
			parent_div.insertAfter(jQuery(this.parent_field));
		}
		else if(!this.replace_container){
			parent_div.appendTo(this.container);
		}
		
		var new_level = this.level +1;
		// NESTED CODE
		var _self = this;
		// have to check again - JS
		if((feed_json.field_options != null? feed_json.field_options.dependent: 'false')  === "true" ){
			element.on("change",function(event,ignore_values){
				if(feed_json.fields[0]){
					var selected_value_id = jQuery(this).children(":selected").attr("id");
					if(typeof(selected_value_id) == "undefined"){
						jQuery(this).siblings(_self.main_element_type).remove();
					}
					else{
						var new_dep_options                = jQuery.extend(true,{}, (_self.custom_field_options || {}));
						    new_dep_options.parent_field   = jQuery(this);
						    new_dep_options.return_element = true;
						    new_dep_options.level          = new_level;
						if(jQuery(this).parent().data("catalog_id")){ // Handling nested fields in chatbot
							new_dep_options.catalog_id = jQuery(this).parent().data("catalog_id");
						}
						
						jQuery.each(feed_json.choices,function(index,obj){
							if(obj.id == selected_value_id){
								new_dep_options.selected_choice = obj;
								return true;
							}
						});
						var values_map;
						    values_map     = ignore_values === undefined ? {} : value_mapping;
						var child_field_dd = users_generic_form_builder.init_cf(feed_json.fields[0], _self.field_type_list, new_dep_options, values_map);
                        jQuery(child_field_dd).find("select").select2();
					}
				}
			});
		}
		if(field_value)
			jQuery(element).val(field_value).trigger('change',true);		
	},
	addTooltip: function(element) {
		var showToolTip = false;
		if (jQuery(this.container).hasClass('fg-fields-container-requester')) {
		   showToolTip = this.name === 'primary_email';
		} else {
		  showToolTip = jQuery(parent_div).hasClass('default-field');
		}
		if(showToolTip) {
			setTimeout(function() {
				var tooltipWrapper = jQuery('<span class="tooltip"></span>');
				tooltipWrapper.attr({
					'title': '<div class="req-agent-fields-tooltip"><p class="tooltip-field">' +
					I18n.t("js_translations.conversational_ui.field_edit_or_delete")
					+'</p><p class="tooltip-field">'
					+I18n.t("js_translations.conversational_ui.field_not_reordered")
					+'</p></div>',
					'data-html': 'true'
				});

				// Wrap the element with the tooltip wrapper
				element.wrap(tooltipWrapper);
			}, 0);
		}
	}
};

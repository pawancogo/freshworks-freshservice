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

var generic_form_builder = {
	initialize_fields : function(field, options, val){
		this.custom_field_options = options;
		this.isAgent = options.isAgent || false ;
		this.parent_div_class 	= options.parent_div_class 	 || "" ;
		this.label_class 	 	= options.label_class 		 || "" ;
		this.label_parent_class = options.label_parent_class || "control-label" ;
		this.element_class		= options.element_class 	 || "" ;
		this.element_parent_class = options.element_parent_class || "control-element" ;
		this.child_dropdown_class = options.child_dropdown_class || "child_dropdown";
		this.container		    = jQuery(options.container)  || jQuery("body");
		this.options_wrapper    = options.options_wrapper    || false; 			// Related to Service Catalog
		this.drag_drop_field 	= options.drag_drop_field    || false; 			// Related to Service Catalog
		this.replace_container  = options.replace_container  || false; 			// Whether to replace the existing container or populate the existing container
		this.disabled 			= !options.enabled 			 || false;
		this.ignore_required    = options.ignore_required    || false; 			// Should Required Check be skipped or not
		this.required 			= this.ignore_required ? false : field.required;
		this.show_required_star = field.required;
		this.placeholder 		= field.placeholder ? unescapeHtml(field.placeholder) : "";
		this.selected_choice    = options.selected_choice 	|| false;			// For populating Nested Fields
		this.parent_field 	    = options.parent_field 		|| ""; 				// For populating Nested Fields
		this.return_element 	= options.return_element 	|| false; 			// Return the element
		this.level 				= options.level || 1; 							// For future use for nested / sectional fields. Use 1 as default.
		this.main_element_type 	= options.main_element_type || "div";
		this.dropdown_blank 	= options.dropdown_blank 	|| false;
		this.send_autocomplete_call = options.send_autocomplete_call || false;
		this.name 				= field.name;
		value_mapping 			= val;
		this.id_value_mapping = options.id_value_mapping || false;
		field_value				= this.id_value_mapping ? (value_mapping[field.id] || "") : (value_mapping[this.name] || "");
		this.catalog_id 		= options.catalog_id || false; 					// Related to Service Catalog
		this.requested_item_edit = options.requested_item_edit || false; 		// Related to Service Catalog
		this.custom 			= field.custom;									// Is custom field or default field
		this.editable 			= (field.editable === undefined) ? true : field.editable;
		this.moduleName 		= options.moduleName || '';
		this.deletable 			= options.editablePropIndependentModule || this.editable;
		this.is_vendor_fields     = options.is_vendor_fields || false;
		this.is_sam_fields		= options.is_sam_fields || false;
		this.is_po_fields		= options.is_po_fields || false;
		this.noSort				= field.noSort || false; //Flag for adding 'notSortable' class on parent wrapper
		this.supportSrEditPage	= options.supportSrEditPage || false;
		this.content_field_label_path = options.content_field_label_path || false;
		this.supportArchiveFields = options.supportArchiveFields || false;
		this.customAttachmentEnabled = options.customAttachmentEnabled || false;
		this.customRteEnabled = options.customRteEnabled || false;
		// options required for Business Rules (BR - START)
		this.brItemId = options.brItemId || null;
		this.brFieldName = field.name;

		if(typeof field_value === 'string') {
			field_value = unescapeHtml(field_value);
		}

		if (this.brItemId) {
			this.brItemIdName = options.brItemId + "~" + this.brFieldName;
			if (options.brParentFieldName) {
				this.brItemIdName = options.brItemId + "~" + (options.brParentFieldName + "_level_" + options.level);
			}
		}
		// options required for Business Rules (BR - END)

		this.is_catalog_field	= options.is_catalog_field || false;

		this.hideDeleteButtonInCustomizer = options.hideDeleteButtonInCustomizer || false;

		var hiddenClass = this.hideDeleteButtonInCustomizer ? ' hidden' : '';
		this.deleteWrapper = "<div class='delete_wrapper options-wrapper tooltip delete-field options" + hiddenClass + "' title='" + I18n.t('js_translations.delete') +"'><i class='icon-trash'></i></div>";
		this.archivedField = this.supportArchiveFields && field.field_options.archived === 'true';
		this.archiveIconWrapper =  '<div class="archive-icon-wrapper options-wrapper tooltip archive-field options" title=' + I18n.t(this.archivedField ? "js_translations.common.restore" : "js_translations.workflows.states.archive") +' ><i class=' + (this.archivedField ? "ficon-reload" : "ficon-archive-active") + '></i></div>';
		this.archivedPill = '<span class="archived-pill">'+ I18n.t('js_translations.portal.archived') +'</span>';
		this.sectionFieldDisabledArchiveIconWarning = '<div class="archive-icon-wrapper options-wrapper tooltip archive-field options" title="' + I18n.t("js_translations.catalog.items.archive_field_warning") +'" ><i class="ficon-archive-active"></i></div>';

		if(this.catalog_id){
			this.name = "requested_item_values[" + this.catalog_id + "][requested_item_value_attributes][" + this.name + "]";
		}
		if(this.requested_item_edit){
			this.name = "catalog_requested_item[requested_item_value_attributes["+this.name+"]]";
		}
		this.element_id = field.id || "";
		if(options.preview){
			this.element_id+="_preview";
		}
		
		if(this.required){
			this.element_class +=" required ";
		}
		this.fieldsWithInvalidPlaceholders = options.fieldsWithInvalidPlaceholders || [];
	},

	// This method used to show the section field archive icon or disabled archive icon in the field initialization based on the child fields archived status
	showSectionFieldArchiveIconWrapper: function(feedJson) {
		var archivedCount = 0;
		for(var i = 0; i < feedJson.fields.length; i++) {
			if(feedJson.fields[i].field_options.archived === 'true') {
				archivedCount = archivedCount+1;
			}
		}
		var allChildFieldsAreArchived = feedJson.fields.length === archivedCount ;
		var controlEle = parent_div.find('> .control-element');

		//Need to disable the section field archive icon if any of the child fields are not archived
		if(!allChildFieldsAreArchived) {
			//adding the section field archived disabled icon
			controlEle.after(this.sectionFieldDisabledArchiveIconWarning);
			//disabling the archive icon
			var archiveIconWrapper = parent_div.find('> .archive-icon-wrapper');
			archiveIconWrapper.addClass('disabled');
		} else {
			//showing archive or restore icon based on field archived status
			controlEle.after(this.archiveIconWrapper);
		}
	},

	// This method handles adding archive/restore icons and pills for all custom fields during field initialization
	handleArchiveInFieldInitialization: function(fieldType, feedJson) {
		if(this.supportArchiveFields && feedJson.custom){
			var isFieldIsSection = feedJson.field_options.isSection === 'true' && feedJson.fields.length;
			var controlEle = parent_div.find('> .control-element');
			var disableArchiveRestoreForRte = (fieldType === 'custom_rich_text') && !this.customRteEnabled;

			//Add the warning that content field archival is restricted in edit field flow
			if(fieldType === 'custom_static_rich_text') {
				var contentFieldWrapper = "<div class='archive-icon-wrapper options-wrapper tooltip archive-field options disabled' title='"+ I18n.t('js_translations.cannot_archive_content') +"'><i class='ficon-archive-disabled'></i></div>";
				controlEle.after(contentFieldWrapper);
			} else if(isFieldIsSection){
				this.showSectionFieldArchiveIconWrapper(feedJson);
			} else if(this.customAttachmentEnabled && fieldType == 'custom_attachment') {
				var attachmentFieldWrapper = "<div class='archive-icon-wrapper options-wrapper tooltip archive-field options disabled' title='"+ I18n.t('js_translations.cannot_archive_attachment') +"'><i class='ficon-archive-disabled'></i></div>";
				controlEle.after(attachmentFieldWrapper);
			} else if (disableArchiveRestoreForRte && this.archivedField) {
				var disabledRestoreWrapper = '<div class="archive-icon-wrapper options-wrapper tooltip archive-field options disabled" data-tooltip-class="rte-plan-restricted-tooltip" title="' + I18n.t('js_translations.cannot_restore_rich_text') + '"><i class="ficon-reload"></i></div>';
				controlEle.after(disabledRestoreWrapper);
			} else {
				controlEle.after(this.archiveIconWrapper);
			}

			//this.archivedField will be true if the field is archived.
			if(this.archivedField) {
				var labelEl = parent_div.find('.control-label');
				var archiveIconWrapper = parent_div.find('.archive-icon-wrapper');
				var addSectionEl = parent_div.find('.add_section');
				//For checkbox, control-element field will come first and then only label will come, but for other type field elements will be the last
				var controlEle = fieldType === 'custom_checkbox' ? labelEl : archiveIconWrapper;

				controlEle.after(this.archivedPill);
				//Adding class to parent_div to make it non sortable
				parent_div.addClass('noSRSort');
				//Disable the Add dynamic section button if the field is archived
				if(addSectionEl.length) {
					addSectionEl.addClass('disabled');
				}
			}
		}
	},
	generateHintMsg: function(allowedFileTypes, displayLimit) {
		if(allowedFileTypes && allowedFileTypes.length) {
			var hintMsg = '';
			var displayedTypes = allowedFileTypes.slice(0, displayLimit);
			var remainingTypes = allowedFileTypes.slice(displayLimit);
			var baseHintMessage = displayedTypes.map(e=>`<span class="truncated-text">${escapeHtml(e)}</span>`).join(',&nbsp;');
			if (baseHintMessage) {
			    hintMsg = I18n.t("js_translations.custom_fields.sr_attachment_hint", {baseHintMessage: baseHintMessage});
			
			    if (remainingTypes.length > 0) {
			        var remainingTypesToolTip = `<span class="tooltip remaining-file-types" data-tooltip-class="remaining-file-types-tooltip" title="${remainingTypes.map(e => escapeHtml(e)).join(', ')}">+${remainingTypes.length}</span>`;
			        hintMsg += remainingTypesToolTip;
			    }
			}
			return hintMsg;
		}
    },
	isFormulaField: function(feed_json) {
		return feed_json.field_options && feed_json.field_options.formula === "true";
	},
	init_cf: function(feed_json, field_type_list, options, val){
		this.isAdminPage = options.isAdminPage || false;
		this.initialize_fields(feed_json,options,val);
		this.field_type_list = field_type_list;
		this.lookup_field_types = {
			lookup_bigint: 501,
			multiselect_lookup: 502
		}
		var construct_input_options = {
			"custom_text" 	    : { class_name : "text"     , input_type : "text"     },
			"custom_email" 	    : { class_name : "text"     , input_type : "email"    },
			"custom_paragraph"  : { class_name : "paragraph", input_type : "textarea" },
			"custom_big_number" : {	class_name : "number"   , input_type : "text"	  },
			"custom_decimal" 	: { class_name : "decimal"  , input_type : "text" 	  },
			"custom_checkbox"   : { class_name : "checkbox" , input_type : "checkbox" },
			"custom_number"   : { class_name : "number" , input_type : "number" },
			"custom_url"   : { class_name : "url" , input_type : "url" },
			"custom_url_set"   : { class_name : "url_set" , input_type : "url" },
			"custom_phone_number"   : { class_name : "phone_number" , input_type : "number" },
			"custom_static_rich_text": { class_name: "static_rich_text reset-colors-in-dark-theme", input_type : "static_rich_text"},
			"custom_attachment"	: { class_name : "attachment", input_type : "file" },
			"custom_rich_text"	: { class_name : "rich-text", input_type : "rich_text" },
			"custom_formula"	: { class_name : "formula", input_type : "formula" }
		}; 

		// Check if it's a formula field by field_options
		var isFormulaField = this.isFormulaField(feed_json);
		// If it's a fresh formula field, type its not set, use the custom_formula field type to open the formula field slider
		var fieldType = (!feed_json.type && isFormulaField) ? "custom_formula" : field_type_list[feed_json.type];
		switch(fieldType){
			case "custom_dropdown":
			case "custom_multi_select_dropdown":
				this.construct_dropdown_field(feed_json);
				break;
			case "custom_lookup_bigint":
			case "custom_multi_lookup":
				this.construct_dropdown_field(feed_json, options);
				break;
			case "custom_auto_complete":
				if(options.send_autocomplete_call)				
					this.construct_auto_complete(feed_json, options);
				else
					this.construct_dropdown_field(feed_json);
				break;
			case "custom_date_time":
			case "custom_date":
				this.construct_date_time_field(feed_json,val);
				break;
			case "custom_static_rich_text":
			    this.construct_content_field(feed_json,construct_input_options[field_type_list[feed_json.type]]);
			    break;
		    case "custom_attachment":
				if(feed_json.field_options && feed_json.field_options.allowed_file_types && typeof feed_json.field_options.allowed_file_types === 'string') {
					feed_json.field_options.allowed_file_types = JSON.parse(feed_json.field_options.allowed_file_types);
				}
				feed_json.hint = this.customAttachmentEnabled ? this.generateHintMsg(feed_json.field_options.allowed_file_types, 4): feed_json.hint;
			    this.construct_attachment_field(feed_json, construct_input_options[field_type_list[feed_json.type]], val);
			    break;
			default: // custom_text, custom_email, custom_paragraph, custom_big_number, custom_decimal, custom_checkbox, custom_rich_text
				this.construct_input_field(feed_json,construct_input_options[fieldType]);
				break;
		}

		if (isFormulaField && feed_json.field_options.help_text) {
			var hintText = '<div class="formula-hint-label-text ellipsis">' + feed_json.field_options.help_text + '</div>';
			parent_div.append(hintText);
		}

		this.handleArchiveInFieldInitialization(field_type_list[feed_json.type], feed_json);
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
		if(this.noSort) parent_div.addClass('notSortable'); //adding this class to make li not sortable
		parent_div.addClass(this.parent_div_class).addClass(this.custom ? 'custom-field' : 'default-field custom-field');
		this.brItemId && parent_div.attr("data-field-section", this.brItemIdName);
	},
	resolvePath: function(obj, path) {
		return path.split('.').reduce(function(acc, key) { return acc && acc[key]; }, obj);
	},
	appendCorruptedPlaceholderWarning: function(labelElement) {
		var corruptedPlaceholderWarning = I18n.t('js_translations.custom_fields.corrupted_placeholder_warning');
		var warningElement = jQuery("<span />")
			.addClass("tooltip ml2 corrupted-placeholder-icon")
			.attr("role", "img")
			.attr("aria-label", corruptedPlaceholderWarning)
			.attr("title", corruptedPlaceholderWarning)
			.append(jQuery("<i />").addClass("ficon-toast-warning text-error").attr("aria-hidden", "true"));
		labelElement.append(warningElement);
	},
	construct_label: function(feed_json, path_to_label){	
		// Appends the file size limit for attachment fields
		if (feed_json.initAttachmentsInput) {
			feed_json.label = feed_json.label + ' ' + I18n.t('js_translations.custom_fields.file_size_limit');
		}
		label_ele = jQuery("<label />").addClass(this.label_class).text(unescapeHtml(path_to_label ? this.resolvePath(feed_json, path_to_label) : feed_json.label));
	
		label_ele.attr("for", feed_json.id);

		this.brItemId && label_ele.attr("data-field-label", this.brItemIdName);

		if(this.show_required_star){
			label_ele.append("<sup class='required_star'>*</sup>");
		}

		if (feed_json.derived && this.isAdminPage) {
			label_ele.append(jQuery("<span />").addClass("shared-field-tag").text(I18n.t('js_translations.common.shared')));
		}

		if (this.fieldsWithInvalidPlaceholders.includes(feed_json.name)) {
			this.appendCorruptedPlaceholderWarning(label_ele);
		}

		label_parent = jQuery("<div />").addClass(this.label_parent_class);
	},
	add_drag_information: function(feed_json){
		if(this.drag_drop_field){
			new_json = jQuery.extend(true,{}, feed_json);
			parent_div.data("raw", new_json);
       		parent_div.data("drag_info", unescapeHtml(feed_json.label));
		}
	},
	set_element_id: function(element){
		if(this.element_id){
			element.attr("id",this.element_id);
		}
	},
	construct_custom_PO_div: function(field_json, field_label, field_id){
		var vendor_code = '', location_code = '';
		if(field_json.name == 'vendor_id'){
			vendor_code = '<select class="select2 mb10" name="'+field_json.name+'" id="'+field_json.id+'" disabled="disabled" tabindex="-1">'+
							'<option>'+I18n.t("js_translations.purchase_order_fields.select_vendor")+'</option>'+
						'</select>';
		}
		else if(field_json.name == 'shipping_address'){
			location_code = '<div class="location-custom-dropdown">'+
								I18n.t("js_translations.purchase_order_fields.add_from_location")+' <span class="ficon-arrow-down"></span>'+
							'</div>';
		}

		return '<div class="span5">' +
					'<div class="control-label">' +
						'<label>'+field_label+'<sup class="required_star">*</sup></label>' +
					'</div>' +
					vendor_code +
					'<div class="control-element">' +
						location_code +
						'<textarea id="'+field_id+'" autocomplete="off" rows="5" placeholder="'+field_json.placeholder+'" disabled="disabled"></textarea>' +
					'</div>' +
				'</div>';
	},
	construct_content_field: function(feed_json,construct_options){
		class_name = construct_options.class_name;
		this.parent_div_class += " " + class_name;
		this.set_parent_div();

		var contentHtml = DOMPurify.sanitize(unescapeHtml(feed_json.label || ''));

		if (this.content_field_label_path) {
				this.construct_label(feed_json, 'field_options.content_name');

				element_parent = jQuery('<div />').addClass(this.element_parent_class).append(contentHtml);

				label_parent.append(label_ele);
				parent_div
						.append(label_parent)
						.append(element_parent)
						.addClass(class_name);
		} else {
				parent_div
						.addClass(class_name)
						.append(contentHtml);
		}

		this.add_drag_information(feed_json);
		if(this.options_wrapper && this.deletable){
		  parent_div.append(this.deleteWrapper);
		}
		if(!this.replace_container){
				parent_div.appendTo(this.container);
		}
	},
	construct_input_field: function(feed_json,construct_options){
		class_name = construct_options.class_name;
		input_type = construct_options.input_type;
		this.parent_div_class += " " + class_name;
		this.set_parent_div();

		if(this.is_po_fields && feed_json.name == "shipping_address"){
			var custom_div = this.construct_custom_PO_div(feed_json, I18n.t('js_translations.purchase_order_fields.shipping_adderess'), feed_json.id) + 
							this.construct_custom_PO_div(feed_json, I18n.t('js_translations.purchase_order_fields.billing_address'), '');

			parent_div.addClass(feed_json.name).append('<div class="row-fluid">'+ custom_div + '</div>');

			this.add_drag_information(feed_json);
			
			if(!this.replace_container){
				parent_div.appendTo(this.container);
			}
			return;
		}

		this.construct_label(feed_json);
		
		var element = null;
		switch(input_type) {
			case "textarea":
				element = jQuery("<textarea autocomplete='off'/>");
				rows = feed_json.field_options.rows || 5;
				element.attr("rows", rows);
				break;
			case "checkbox": element = jQuery("<input type='checkbox'/>"); break;
			case "url" : element = jQuery("<input type='url' class='url' autocomplete='off'/>"); break;
			case "email" : element = jQuery("<input type='email'autocomplete='off'/>"); break;
			case "rich_text": 
				var uniqueId = feed_json.id || ItilUtil.generateUniqueId(16, true);
				element = jQuery("<textarea autocomplete='off' class='rich-text' id='rich-text-element" + "_" + uniqueId + "' />"); break;
			case "formula":
				element = jQuery("<input type='text' autocomplete='off' disabled/>").addClass(class_name);
				break;
			default: 
				element = jQuery("<input type='text' autocomplete='off'/>").addClass(class_name);
		}
		element.addClass(this.element_class);

		this.brItemId && element.attr('data-field-name', this.brItemIdName);

		if(input_type !== "checkbox" && input_type !== "content"){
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
			if(this.options_wrapper && this.deletable){
				parent_div.append(this.deleteWrapper);
			}
			parent_div.append(element_parent);
		}
		else{
			parent_div.append(element_parent);
			parent_div.append(label_parent);
			if(this.options_wrapper && this.deletable){
				parent_div.append(this.deleteWrapper);
			}
		}
		this.add_drag_information(feed_json);
		if(!this.replace_container)
			parent_div.appendTo(this.container);
		
		if(input_type === "rich_text") {
			if (this.element_id) {
				var uniqueId = this.element_id + "-" + ItilUtil.generateUniqueId(16, true); // When using Shift + Drag, the field gets duplicated with the same ID across multiple instances. To prevent this, we are assigning a unique ID to each element.
				element.attr("id", uniqueId);
			}
			var redactorElementId = element.attr('id');
			invokeRedactor(redactorElementId, 'dynamic-form-rich-text', 'id');
		}

	},
	construct_date_time_field: function(feed_json,date_time_val){
		this.parent_div_class += " date ";
		this.set_parent_div();
		this.construct_label(feed_json);
		date_time_box = jQuery("<div class='date_time_box' />").addClass(this.element_parent_class);

		this.brItemId && date_time_box.attr('data-field-name', this.brItemIdName);

		this.placeholder = getDateFormat("datetime_placeholder").toUpperCase();
		element = jQuery("<input type='text' class='datepair date' size='30' placeholder='"+this.placeholder+"' />");

		this.brItemId && element.attr('data-field-name', this.brItemIdName + "_date");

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

		this.brItemId && time_element.attr('data-field-name', this.brItemIdName + "_time");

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
		if(this.options_wrapper && this.deletable){
			parent_div.append(this.deleteWrapper);
		}
		parent_div.append(date_time_box);
		this.add_drag_information(feed_json);
		if(!this.replace_container)
			parent_div.appendTo(this.container);
	},
	
	construct_auto_complete : function(feed_json, options){	
		this.parent_div_class += " autocomplete_dropdown";
		var lookupAutoSearchUrl = '/lookup_choices';
		var moduleId = options && options.module;
		var actorId = options && options.actorId; //for eob portal
		var lookupFieldTypes = this.lookup_field_types;
		var excludeObjIds = options.excludeObjIds;
		var templateId = options && options.template_id;
		this.set_parent_div();
		this.construct_label(feed_json);
		element = jQuery("<input type='text' autocomplete='off' class='autocomplete_dropdown'/>").addClass(this.element_class);
		element.attr('placeholder', feed_json.placeholder);

		this.brItemId && element.attr('data-field-name', this.brItemIdName);

		this.set_element_id(element);		
		element.attr("name", (options.customPrefix || '') + this.name);	// this.name is added with customPrefix to avoid duplicate names in the form
		element_parent = jQuery("<div />").addClass(this.element_parent_class);
		element_parent.append(element);
		label_parent.append(label_ele);	
		parent_div.append(label_parent);
		parent_div.append(element_parent);			
		parent_div.appendTo(this.container);		
		jQuery(element).val(typeof (field_value) === 'object' ? field_value.id : field_value);
		if(this.disabled){
			element.attr("disabled",true);
		}
		if(field_value && feed_json.type === lookupFieldTypes['multiselect_lookup']){
			if (!(field_value instanceof Array)){
				field_value = [field_value];
			}
			field_value.map(function (result){
				if(result['name']){
					result['text'] = result['name'];
					delete result['name'];
				}
			})
		}

		function lookup_type(type) {
			return (lookupFieldTypes.lookup_bigint === type || lookupFieldTypes.multiselect_lookup === type)
		}
		
		function getRequestObj(term, feed_json) {
			//if not a lookup source send the link from default link
			var fieldName = excludeObjIds ? feed_json.name.substring(0, feed_json.name.lastIndexOf('_')) : feed_json.name;
			if (!lookup_type(feed_json.type)) {
				return {
					q: term, // search term
				};
			} else {
				var requestObj = {
					q: term,
					field_name: fieldName,
					item_id: actorId || feed_json.form_id,
          			module: moduleId || 'service_catalog',
					field_hash: fieldsValuesForCondition(feed_json)
				};
				if(moduleId === 'document_template' && templateId) {
					requestObj.template_id = templateId;
				}
				return requestObj;
			}
		}
		function fieldsValuesForCondition(feed_json) {
			var lookupFieldCondition = feed_json.field_options.conditions;
			if (typeof lookupFieldCondition === 'string') {
				lookupFieldCondition = JSON.parse(lookupFieldCondition);
			}

			var fields = [],
				fieldValueHash = {},
				level;

			if (
				lookupFieldCondition !== undefined &&
				lookupFieldCondition.requester &&
				lookupFieldCondition.agent
			) {
				fields = lookupFieldCondition.agent.filter(
					function(x) {
						return x.parent_value === "item_fields";
					}
				);

				fields.concat(
					lookupFieldCondition.requester.filter(
						function(x) {
							return x.parent_value === "item_fields";
						}
					)
				);

				fields.each(
					function(field) {
						fieldValueHash[field.value] =
							jQuery("[data-field-name ='" + feed_json.form_id + "~" + field.value + "']").val();

						if (moduleId === 'employee_onboarding') {
							fieldValueHash[field.value] = jQuery("[name ='" + field.value + "']").val();
						}

						if (field.nested_rules !== undefined) {
							level = 1;
							field.nested_rules.each(
								function(nf) {
									level = level + 1;
									fieldValueHash[nf.name] =
										jQuery("[data-field-name ='" + feed_json.form_id + "~" + field.value + "_level_" + level + "']").val();

									if (moduleId === 'employee_onboarding') {
										fieldValueHash[nf.name] = jQuery("[name ='" + field.value + "']").val();
									}
								}
							)
						}
					}
				);
			}

			return fieldValueHash;
		}

		var localElement = element;
		var minInput = 2;
		if(feed_json.field_options.bo_id !== undefined){
			minInput = 0;
		}
		var autoCompleteOptions = {
			placeholder : feed_json.placeholder || feed_json.type === lookupFieldTypes['lookup_bigint'] ? "..." : "",
				minimumInputLength: minInput,
				ajax: {
				//if not a lookup source send the link from default link
				  url: lookup_type(feed_json.type) ? lookupAutoSearchUrl : feed_json.link,
				  type: 'GET',
				  data: function (term) {
				  	return getRequestObj(term, feed_json)
				  },
				  results: function(data){
				  	var filteredData = data.results;

				  	// get the BR validator object
				  	var brValidator = window.serviceRequestBRFormValidator;

				  	// search edit page validators if new page validator is not present
				  	if (!brValidator) {
				  		var reqItemForm = jQuery(localElement).closest("form");
				  		if (reqItemForm && window.editReqItemValidators) {
				  			var validatorKey = "editReqItemValidator" + reqItemForm.attr("data-br-requested-item-id");
				  			brValidator = window.editReqItemValidators[validatorKey];
				  		}
				  	}

					if (brValidator) {
						filteredData = brValidator.applyPopulateRemoveOnAjaxResponse(feed_json.form_id, feed_json.name, data.results);
					}

					var displayAttribute = feed_json.field_options.display_attribute || 'value';
					//Response from server should be in the format: {results : [{id: "1", text: "test"},{id: "2", text: "test21"}]}
					return { 
						// Lookup_Field check and changing 'value' key to 'text' key for select2 support
						results : lookup_type(feed_json.type) ? 
						filteredData.map(function (result) {
							result['text'] = result[displayAttribute];
							delete result[displayAttribute];
							return result;
						}).filter(function (finalResult) {
								return !excludeObjIds || excludeObjIds.find(function(id) {
									return finalResult.id !== id;
								})
						}) :
						filteredData
					};
				  }
				}
		};
		// Lookup_field check
		if (lookup_type(feed_json.type)) {
			jQuery.extend(autoCompleteOptions,
				{
					initSelection: function (element, callback) {
						if(feed_json.type === lookupFieldTypes['lookup_bigint']){
							callback({ id: field_value.id, text: field_value.name });
						} else {
							callback(field_value);
						}
          },
          formatResult: function (entity) {
            if(entity.asset_tag || entity.serial_number){
              return "<div class='select2-result-lookup clearfix'>" + "<span class='select2-result-agent-meta'></span>" + "<span class='option-lookup-email'>" +  escape_tags(entity.text)  + "</span> <div><span class=''>"+I18n.t('js_translations.cmdb.asset_tag')+"</span>: <span class='option-lookup-email'>" +  escape_tags(entity.asset_tag || '-')  +"</span> <span class=''>"+I18n.t('js_translations.cmdb.serial_number')+"</span>: <span class='option-lookup-email'>" +  escape_tags(entity.serial_number || '-')  +"</span> </div></div>";
            }else{        
              return "<div class='select2-result-lookup clearfix'>" + "<span class='select2-result-agent-meta'></span>" + "<span class='option-lookup-email'>" +  escape_tags(entity.text || '')  + "</span> </div>";
            }
          },
					allowClear: true,
					closeOnSelect: true,
					triggerChange: true,
					templateResult: function(entity) {
						return entity.length ? entity[0].text : entity.text;
					}
				});
		}
		var data = {};
		if(feed_json.type === lookupFieldTypes['multiselect_lookup']) {
			data["url"] = "/lookup_choices?field_name="+feed_json.name+"&item_id="+feed_json.form_id+"&module=service_catalog";
			data["default-value"] = field_value;
			autoCompleteOptions["multiple"] = true;	
		} else {
			data["url"] = feed_json.link;
			data["placeholder"] = feed_json.placeholder;
		}

		jQuery(element).data(data).select2(autoCompleteOptions);

		this.applySelect2AccessibilityAttributes(element);
		
		if(field_value && feed_json.type === lookupFieldTypes['multiselect_lookup']){
			var value = [];
			jQuery.each(field_value,function(index, element){
				value.push(element.id);
			});
			jQuery(element).val(value).trigger('change');
		}
		if(feed_json.type === lookupFieldTypes['multiselect_lookup']) {
			var multilookup_el = 'input[name="' + this.name + '"]';
			this.resetmultiselectDropdown(jQuery(multilookup_el));
		}

		jQuery(parent_div).find('.select2-chosen').text(typeof (field_value) === 'object' ? field_value.name : field_value);
	},

	construct_dropdown_field: function(feed_json, options){
		// regex_validity = feed_json.regex;
		this.parent_div_class += " dropdown ";
		if (feed_json.hideField) {
			this.parent_div_class += "hide force-hide";
		}
		var self =this;
		var lookupLocations = options && options.location_lf_options;
		var options = options || self.custom_field_options;
		this.set_parent_div();

		if (this.is_po_fields) {
			if (feed_json.name == "vendor_id") {
				var custom_div = this.construct_custom_PO_div(feed_json, feed_json.label, '');
				parent_div.addClass(feed_json.name).append('<div class="row-fluid">' + custom_div + '</div>');
				this.add_drag_information(feed_json);
				if (!this.replace_container) {
					parent_div.appendTo(this.container);
				}
				return;
			}
			if (feed_json.name == "currency_code") {
				this.element_class = "currency-field"
			}

			if (feed_json.name == "department_id") {
				this.element_class = "department-field"
			}
		}

		this.construct_label(feed_json);
		var fieldType = this.field_type_list[feed_json.type];
		var custom_select_placeholder = DOMPurify.sanitize(I18n.t("js_translations.lookup_fields.select_txt") + " " + feed_json.label);
		if(fieldType === "custom_multi_lookup" || fieldType === "custom_multi_select_dropdown") {
			var element = jQuery("<select class='select2' multiple='true'/>").addClass(this.element_class);
			element.attr({
				"name": this.name + "[]",
				"data-placeholder": custom_select_placeholder
			});
			feed_json.placeholder = feed_json.placeholder || custom_select_placeholder;
			parent_div.addClass('disable-hover-effect');
		}else{
			var element = jQuery("<select class='select2'/>").addClass(this.element_class);
			element.attr("name",this.name);
		}

		parent_div.data('field-name', feed_json.name);

		this.brItemId && element.attr('data-field-name', this.brItemIdName);

		this.set_element_id(element);
		var choices = feed_json.choices || [];
		if ((fieldType === "custom_lookup_bigint" || fieldType === "custom_multi_lookup") && !lookupLocations) {
			element.append("<option >" + custom_select_placeholder + "</option>")
		}

		if (typeof (lookupLocations) !== 'undefined' && typeof (feed_json.field_options.data_source) !== 'undefined' && feed_json.field_options.data_source !== "1") {
			this.construct_auto_complete(feed_json, options);
			return false;
		}
		if(feed_json.field_options.isSection  !== "true" && feed_json.field_options.dependent === "true"){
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
				return //Do not show 3rd nested field (or above in future) when there are no options to show
			}
		}
		if(fieldType === 'custom_multi_select_dropdown' || fieldType === 'custom_multi_lookup') {
			element.append("<option value=''></option>");
		}else if(this.dropdown_blank){
			element.append("<option value=''> ... </option>");
		}

		if (lookupLocations && feed_json.field_options.data_source === "1") {
			var NestedLevelOptions = ""
			function fetchLevel(lookupLocations) {
				lookupLocations.forEach(function (location, k) {
					NestedLevelOptions += "<option value=" + location.metadata.id + " class='level" + location.metadata.level + "'>" + location.metadata.name + "</option>";
					if (typeof (location.children) !== 'undefined') {
						fetchLevel(location.children)
					}
				})
			}
			fetchLevel(lookupLocations);
			element.append(NestedLevelOptions);
			// Set values after all options are added
			if(fieldType === 'custom_multi_lookup' && field_value) {
				var valuesArr = [];
				if(Array.isArray(field_value)) {
					jQuery.each(field_value, function(index, option) {
						valuesArr.push(option.id);
					});
				}
				element.val(valuesArr);
			}
		}
		var optionList = [];
		if(fieldType === "custom_multi_select_dropdown" || fieldType === 'custom_multi_lookup') {
			if(typeof field_value == 'string') {
				field_value = field_value.split(",");
			}
			jQuery.each(choices, function (index, choice) {
				var selected = false;
				jQuery.each(field_value, function (index, val) {
					if((val.id || val) === choice.id) {
						selected = true;
					}
				});
				var option = jQuery("<option value='" + self.escapeQuotes(choice.id) + "' id='" + self.escapeQuotes(choice.id) + "'>" + choice.value + "</option>");
				if (selected) {option.attr("selected", true);}
				optionList.push(option);
			});
		} else {
			jQuery.each(choices,function(index,choice){
				var displayValue = choice.translated_value ? choice.translated_value : choice.value;
				if(self.is_catalog_field){
					var unescapeChar = unescapeHtml(choice.value); // To avoid double time escaping to old customers(eg. Full &amp; Partial --> Full &amp;amp; Partial)
					var escapeChar = self.escapeQuotes(escapeHtml(unescapeChar)); //To avoid HTML breakage bcz of quotes(Eg. "I'm testing")
					optionList.push("<option value='"+ escapeChar +"' id='"+self.escapeQuotes(choice.id)+"'>"+displayValue+"</option>");
				}else{
					optionList.push("<option value='"+self.escapeQuotes(choice.value)+"' id='"+((self.is_vendor_fields || self.is_po_fields || self.is_sam_fields) ? choice.id : self.escapeQuotes(choice.id))+"'>"+displayValue+"</option>");
				}
			});
		}
		element.append(optionList);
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
		if(this.options_wrapper && this.deletable){
			parent_div.append(this.deleteWrapper);
		}
		parent_div.append(element_parent);

		// Add section options 
		// is derived(shared field) - prevent adding section for derived fields
		if(!feed_json.derived && feed_json.field_options.dependent !== "true" && this.drag_drop_field && (!this.is_vendor_fields && !this.is_po_fields && !this.is_sam_fields) && fieldType  !== "custom_lookup_bigint" && fieldType  !== "custom_multi_select_dropdown" && fieldType != "custom_multi_lookup"){ //Not for nested fields or derived fields
			var add_section_div = jQuery("<div class='add_section'><span class='ficon-add-white'></span>"+ I18n.t("js_translations.dynamic_section.add_dynamic_sections") +"</div>")
			if(jQuery(".is_section").length >= 5){
				add_section_div.addClass("disabledButton");
			}
			parent_div.append(add_section_div);
		}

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

		// NESTED CODE
		var mainElementType = self.main_element_type;
		var fieldTypeList = self.field_type_list;
		if(feed_json.field_options.isSection  !== "true" && feed_json.field_options.dependent  === "true" ){
			element.on("change",function(event,ignore_values){
				if(feed_json.fields && feed_json.fields[0]){
					var selected_value_id = jQuery(this).children(":selected").attr("id");
					if(typeof(selected_value_id) == "undefined"){
						jQuery(this).siblings(mainElementType).remove();
					}
					else{
						var levelIndicator = jQuery(this).parents(".nested_field").attr("class").split("level_")[1]
						var new_level = levelIndicator ? parseInt(levelIndicator[0])+1 : 2;
						var new_dep_options = jQuery.extend(true,{}, (options || {}));
						new_dep_options.parent_field = jQuery(this);
						new_dep_options.return_element = true;
						new_dep_options.level = new_level;

						var brNameAttr = jQuery(this).attr('data-field-name');
						if (brNameAttr) {
							brNameAttr = brNameAttr.split("_level_")[0];
							new_dep_options.brItemId = brNameAttr && brNameAttr.split("~")[0];
							new_dep_options.brParentFieldName = brNameAttr && brNameAttr.split("~")[1];
						}

						if(jQuery(this).parent().data("catalog_id")){ // Handling nested fields in chatbot
							new_dep_options.catalog_id = jQuery(this).parent().data("catalog_id");
						}
						
						jQuery.each(feed_json.choices,function(index,obj){
							if(unescapeHtml(obj.id) == selected_value_id){
								new_dep_options.selected_choice = obj;
								return true;
							}
						});
						var values_map;
						values_map = ignore_values === undefined ? {} : value_mapping;
						var child_field_dd = generic_form_builder.init_cf(feed_json.fields[0], fieldTypeList, new_dep_options, values_map);
                        jQuery(child_field_dd).find("select").select2();
					}
				}
			});
		}
		else if(feed_json.field_options.isSection  === "true"){
			if(!this.options_wrapper){
				//Custom Field Rendering Page
				if(feed_json.field_options.section_info.length){
					feed_json.field_options.section_info = JSON.parse(feed_json.field_options.section_info);
					var isCatalogField = self.is_catalog_field;
					var isAgent = self.isAgent;
					var supportSrEditPage = self.supportSrEditPage;
					element.on("change",function(event,ignore_values){
						var selectedId = jQuery(this).find(":selected").attr("value") || "";
						var selectedIdMod = selectedId.replace(/\ /g, '_');
						if(isCatalogField){
							selectedIdMod = unescapeHtml(selectedIdMod);
						}
						var parent = jQuery(this).parents(".custom-field");
						var sectToShow = selectedIdMod ? jQuery(".field_placeholder_"+feed_json.id+"."+selectedIdMod.replace(/[!"#$%&'()*+,\\./:;<=>?@[\]^`{|}~]/g, '\\$&')) : "";
						jQuery(".field_placeholder_"+feed_json.id).hide();
						feed_json.field_options.section_info.each(function(secVal, ind){
							if(jQuery.inArray(selectedId, secVal.sectionChoices) != -1){
								if(sectToShow.length){
									sectToShow.show();
								}
								else if(secVal.sectionFields.length){
									var placeholderDiv = jQuery("<div class='field_placeholder_"+self.escapeQuotes(feed_json.id)+" "+self.escapeQuotes(selectedIdMod)+"'></div>");
									placeholderDiv.insertAfter(parent);
									var reqFields = [];
									secVal.sectionFields.each(function(sectionField){
										feed_json.fields.each(function(field){
											if(field.id === sectionField){
												reqFields.push(field);
												return false;
											}
										});
									});
									var new_dep_options = jQuery.extend(true,{}, (options || {}));
									var values_map, newField;
									new_dep_options.selected_choice = false;
									new_dep_options.container = ".field_placeholder_"+feed_json.id+"."+selectedIdMod.replace(/[!"#$%&'()*+,\\./:;<=>?@[\]^`{|}~]/g, '\\$&');
									new_dep_options.return_element = true;
									values_map = ignore_values === undefined ? {} : value_mapping;
									reqFields.each(function(field,index){
										if(isAgent || !field.field_options || field.field_options.visible_in_portal !== "false"){
										  if(fieldTypeList[field.type] !== "custom_static_rich_text" || jQuery('.tabs li.active').text().split(' ')[0].toLowerCase() !== "requested"){

										  var brSectionAttr = jQuery(parent).attr('data-field-section');
										  if (brSectionAttr) {
										  	new_dep_options.brItemId = brSectionAttr.split("~")[0];
										  	new_dep_options.brParentFieldName = "";
										  }
										
										  	if(supportSrEditPage && field.field_options.requester_can_edit) { //edit flag check for service request
												new_dep_options.enabled = (field.field_options.requester_can_edit === "true");
											}
											var secFieldType = fieldTypeList[field.type];
											if (secFieldType === 'custom_attachment') {
												field['initAttachmentsInput'] = true;
												if (typeof values_map === 'object' && !Object.keys(values_map).length) {
													values_map = '';
												}
											}
											newField = generic_form_builder.init_cf(field, fieldTypeList, Object.assign({}, new_dep_options), values_map);
											newSelectField = newField.find("select");
											newSelectField.length && newSelectField.select2();
											
											var secLookupLocations = new_dep_options && new_dep_options.location_lf_options;
											if(secFieldType === 'custom_multi_select_dropdown' || (secFieldType === 'custom_multi_lookup' && secLookupLocations)) {
												self.resetmultiselectDropdown(newField);
													if(_.isArray(newSelectField.select2('val')) && newSelectField.select2('val').length == 0){
														newSelectField.select2("val","");
														newField.find('input[type="text"].select2-input')
															.attr('placeholder', newSelectField.data('placeholder'))
															.css('width', '100%');
													}
											}
										 }	
										}

									});
								}
							}
						});
					});
				}
			}
		}
		if (field_value && fieldType !== "custom_multi_select_dropdown" && fieldType !== "custom_multi_lookup") {
			//check if data source is present and trigger based on the value 
			var hasDataSource = lookupLocations && feed_json.field_options && feed_json.field_options.data_source === "1";
			if(self.is_catalog_field){
				jQuery(element).val(hasDataSource ? field_value.id : field_value).trigger('change', true);
			}else{
				var val = (hasDataSource ? field_value.id : field_value) || '';
				jQuery(element).val(String.prototype.unescapeHTML ? val.unescapeHTML() : val.fs_unescapeHTML()).trigger('change', true);
			}
		}
		if(fieldType === 'custom_multi_select_dropdown' || (fieldType === 'custom_multi_lookup' && lookupLocations)) {
			self.resetmultiselectDropdown(element);
		}
		if(self.supportSrEditPage) element.select2();

		// added setTimeout to add attributes after DOM element created
		setTimeout(function() {
			self.applySelect2AccessibilityAttributes(element);
		}, 0);
	},
	construct_attachment_field: function(feed_json, options, val){
		this.parent_div_class += " " + options.class_name;
		this.set_parent_div();
		this.construct_label(feed_json);
		label_ele.attr('for', '');
		label_parent.append(label_ele);
		parent_div.append(label_parent);
		var requiredText = this.required ? 'required' : '';
		var element = 	'<div class="attachment-info hide">'
							+ '<span class="attachment-count-wrapper">' + I18n.translate('js_translations.multifile_attachments.uploaded_files') + ': <span class="attachment-count" aria-live="assertive" aria-atomic="true">0</span></span>'
							+ '<button type="button" class="remove-all" aria-label="' + I18n.translate('js_translations.multifile_attachments.remove_all') + '">' + I18n.translate('js_translations.multifile_attachments.remove_all') + '</button>'
						+ '</div>'
						+ '<div class="attachment-list" aria-live="assertive" aria-atomic="true"></div>'
						+ '<label for="' + feed_json.id + '">'
							+ `<img src=${this.customAttachmentEnabled ? "/images/itil/attachment.svg" : "/images/itil/eob/file.svg"} class="file-icon" aria-hidden="true"></i>`
							+ I18n.translate(this.customAttachmentEnabled ? "js_translations.custom_fields.supported_file_types_placeholder" : "js_translations.custom_fields.attachment_placeholder")
							+ '<input ' + ( val !== '' && typeof val === 'object' && Object.keys(val).length !== 0 ? 'disabled' : '') + ' type="file" name="' + feed_json.id + '" class="attachment-input ' +  requiredText + ' hide" multiple="" id="' + feed_json.id + '" accept="' + (feed_json.field_options.formserv_accepted_file_types || '').split(',').map(function(extension){ return '.' + extension.trim() }).join(',') + '">'
						+ '</label>';
		var hintText = 	'<label class="attachment-hint-text">' + (feed_json.hint || '') + '</label>';

		element_parent = jQuery('<div />').addClass(this.element_parent_class + ' attachment-input ' +  requiredText).attr('id', 'attachment-input-' + feed_json.id);
		element_parent.append(element);
		parent_div.append(element_parent);
		if (feed_json.initAttachmentsInput || this.customAttachmentEnabled) {
			parent_div.append(hintText);
		}
		this.add_drag_information(feed_json);
		if(this.options_wrapper && this.deletable) {
			parent_div.append(this.deleteWrapper);
		}
		if(!this.replace_container) {
			parent_div.appendTo(this.container);
		}
		if (feed_json.initAttachmentsInput) {
			if (typeof jQuery.fn.attachmentUpload === 'function') {
				jQuery('#attachment-input-' + feed_json.id).attachmentUpload({
					fieldName: feed_json.name + '[]',
					maxFiles: +feed_json.field_options.formserv_maximum_number_of_files,
					maxFileSize: MAX_ATTACHMENT_LIMIT * 1024 * 1024,
					acceptedFormats: (feed_json.field_options.formserv_accepted_file_types || '').split(','),
					uploadEndpoint: API_V2_PATH + '/itil_attachments'
				});
			} else if (val) {
				var attachmentList = '';
				(val[feed_json.id] || []).forEach(function(file) {
					attachmentList += '<div class="attachment-item">' +
                                    '<img src="/images/itil/eob/file-gray.svg" class="attachment-icon" aria-hidden="true" alt="' + file.name + '">' +
                                    '<div class="attachment-name ellipsis ml8" title="' + file.name + '">' + file.name + '</div>' +
                                    '<a class="attachment-download" target="_blank" href="' + file.canonical_path + '?download=true">' +
                                    '<img class="attachment-download" src="/images/portal_v2/download-hover.svg">' +
                                    '</a>' +
                                    '</div>';
                });
				parent_div.find('.attachment-input')
					.addClass('attachment-field-list')
					.removeClass('attachment-input')
					.html(attachmentList || '-');
			}
		}
	},
	escapeQuotes: function(str){
		return str ? str
		  .replace(/"/g, '&quot;')
		  .replace(/'/g, '&apos;') : str;
	},
	unEscapeQuotes: function(str){
		return str ? str
		  .replace(/&quot;/g,'"')
		  .replace(/&apos;/g,"'") : str;
	},

	resetmultiselectDropdown: function(element){
		jQuery(element).on('change',function(){
			if(!element.val()){
				jQuery(element).select2("val","");
			}
		});
	},

	applySelect2AccessibilityAttributes: function(element){
		if(!element) return;
		var parent = element.parent();
		var select2container = '.select2-container';
		
		parent.find(select2container+' input.select2-focusser').attr('aria-label',I18n.lookup('portal.aria.select_block'));
		parent.find(select2container).attr('role', 'combobox');
	}
};

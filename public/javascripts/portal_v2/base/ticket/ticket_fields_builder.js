/*
  TicketFieldsBuilder 
    - Enhanced from chatbotTicketFieldsBuilder with minimal jQuery

  General HTML Structure Returned : 
  <main_element_type class= 'parent_class'>
    <div class="label_parent_class">
      <label class="labelClass">
        Label
      </label>
    </div>
    <div class="element_parent_class">
      <div class="element_class">
      Element
      </div >
    </div>
  </main_element_type>
*/

var DEAFULT_TICKET_BUILDER_OPTIONS = {
  parent_class         : '',
  labelClass           : '',
  label_parent_class   : 'control-label' ,
  element_class        : '',
  element_parent_class : 'control-element',
  container            : jQuery('main'),
  placeholder          : '',
  parent_field         : '',              // For populating Nested Fields
  level                : 1,               // For future use for nested / sectional fields. Use 1 as default.
  main_element_type    : 'fieldset',
  dropdown_blank       : false,
  dropdown_disabled    : false
}

var TicketFieldsBuilder = function(jsonData, options, ticketFieldValues) {
  if(!(this instanceof TicketFieldsBuilder))
    return new TicketFieldsBuilder(jsonData, options, ticketFieldValues);
  
  this.custom_options = options;
  this.jsonData = jsonData;
  this.ticketFieldValues = ticketFieldValues || {};
  if(this.jsonData.field_options && this.jsonData.field_options.bo_id) {
    $LAB.script(LAB_URL_LIST.serializeJson)
  }
  this.initializeFields();

  if(this.disabled && !FEATURES.business_rules){
    this.constructLabelValue(jsonData);
    return
  }

  this.renderFields();
}

TicketFieldsBuilder.prototype = {

  initializeFields: function() {

    Object.assign(this, DEAFULT_TICKET_BUILDER_OPTIONS, this.custom_options);

    this.container            = jQuery(this.custom_options.container)[0]  || jQuery('body')[0];
    this.disabled             = (!this.jsonData.editable_in_portal && this.jsonData.visible_in_portal) || false;
    this.required             = this.jsonData.required_in_portal || false;
    this.name                 = this.jsonData.name;
    this.field_value          = (this.jsonData.value !== null && this.jsonData.value !== undefined) ? this.jsonData.value : '';
    this.default_field        = this.jsonData.default || false;                  // Is custom field or default field
    this.element_id           = this.jsonData.id || '';
    this.parent_name          = this.jsonData.parent_name;

    var fieldNameMapping = {
      'default_subject'     : 'helpdesk_ticket[subject]',
      'default_status'      : 'helpdesk_ticket[status]',
      'default_urgency'     : 'helpdesk_ticket[urgency]',
      'default_impact'      : 'helpdesk_ticket[impact]',
      'default_priority'    : 'helpdesk_ticket[priority]',
      'default_group'       : 'helpdesk_ticket[group_id]',
      'default_agent'       : 'helpdesk_ticket[responder_id]',
      'default_department'  : 'helpdesk_ticket[department_id]',
      'default_category'    : 'helpdesk_ticket[category]',
      'sub_category'        : 'helpdesk_ticket[sub_category]',
      'item_category'       : 'helpdesk_ticket[item_category]',
      'default_description' : 'helpdesk_ticket[ticket_body_attributes][description_html]',
      'default_requester'   : 'helpdesk_ticket[email]',
      'default_workspace'   : 'helpdesk_ticket[workspace_id]'
    }

    if(this.jsonData.default){
      // DEFAULT FIELDS
      this.name = fieldNameMapping[this.jsonData.field_type];
      if(this.jsonData.field_type === 'default_description'){
        this.parent_class +=' default_description ';
        if(this.required)
          this.element_class += ' required_froala ';
      }
    }
    else{
      // CUSTOM FIELDS
      if(this.jsonData.field_type === 'custom_date'){
        this.date_name = 'helpdesk_ticket[custom_field]['+this.name+'_date]';
        this.time_name = 'helpdesk_ticket[custom_field]['+this.name+'_time]';
      }
      else{
        this.name = 'helpdesk_ticket[custom_field]['+this.name+']';
      }
    }
  },

  renderFields: function() {

    var construct_input_options = {
      'default_subject' : { 
        class_name : 'text',
        input_type : 'text'     
      },
      'default_description' : {
        class_name : 'paragraph',
        input_type : 'textarea'
      },
      'custom_text' : {
        class_name : 'text',
        input_type : 'text'
      },
      'custom_email' : {
        class_name : 'text',
        input_type : 'email'
      },
      'custom_paragraph' : {
        class_name : 'paragraph',
        input_type : 'textarea'
      },
      'custom_number' : {
        class_name : 'number',
        input_type : 'text'
      },
      'custom_decimal' : {
        class_name : 'decimal',
        input_type : 'text'
      },
      'custom_checkbox' : {
        class_name : 'checkbox',
        input_type : 'checkbox'
      },
      'custom_content' : {
        class_name : 'content',
        input_type : 'content'
      }
    };
    
    switch(this.jsonData.field_type) {
      case 'default_group':
        this.element_id = 'helpdesk_ticket_group_id';
        this.constructDropdownField();
        break;

      case 'default_agent':
        this.element_id = 'helpdesk_ticket_responder_id';

      case 'nested_field':
      case 'default_status':
      case 'default_urgency':
      case 'default_impact':
      case 'default_priority':
      case 'default_category':
      case 'sub_category':
      case 'item_category':
      case 'custom_dropdown':
      case 'custom_multi_select_dropdown':
      case 'custom_lookup':
      case 'custom_multi_lookup':
      case 'default_workspace':
        this.constructDropdownField();
        break;

      case 'default_requester':
        this.constructDefaultRequester();
        break;

      case 'default_department':
        this.element_id = 'helpdesk_ticket_department_id';
        this.labelClass += ' department-label ';
        // Department Feature
        // this.jsonData.department_feature ? this.construct_auto_complete(this.jsonData) : this.constructDropdownField(this.jsonData);
        if(FEATURES.department_search) {
          this.constructSearchField();
        }
        else {
          this.constructDropdownField();
        }
        break;

      case 'custom_date':
        this.constructDateTimeField();
        break;

      case 'default_description':
        this.constructInputField(construct_input_options[this.jsonData.field_type]);
        invokeFroala('[name="' + this.name + '"]',  FROALA_OPTIONS);
        break;

      case 'custom_content':
        this.constructContentField(construct_input_options[this.jsonData.field_type]);
        break;

      // custom_text, custom_email, custom_paragraph, custom_big_number, custom_decimal, custom_checkbox
      default: 
        this.constructInputField(construct_input_options[this.jsonData.field_type]);
        break;
    }
  },

  // Construct the parent (fieldset) container for the given field
  setParentContainer: function() {
    this.parentContainer           = document.createElement(this.main_element_type)
    this.parentContainer.id        = 'ticket-field-' + this.element_id;
    var parentClass = this.parent_class;
    if(PORTAL.multi_workspace_mode && this.jsonData.field_name==='workspace_id' || this.jsonData.workspace_id === PORTAL.global_workspace_display_id){
      parentClass+=' global-field';
    }
    this.parentContainer.className = parentClass;
    this.parentContainer.setAttribute('data-field-id', this.element_id);
    this.jsonData.workspace_id && (this.parentContainer.setAttribute('data-workspace-id', this.jsonData.workspace_id));
  },

  // Sets the necessary attributes of the given element for required validation
  setRequired: function(element) {
    if(this.required) {
      element.classList.add('required');
      element.setAttribute('required', true);
      element.setAria('required', true);
    }
  },

  constructLabel: function() {
    this.labelElement           = document.createElement('label');
    this.labelElement.className = this.labelClass;
    this.labelElement.innerHTML = this.jsonData.label;
    this.labelElement.setAttribute('for', this.element_id);
    if(this.jsonData.field_type === 'nested_field' || this.jsonData.field_type === 'default_category' && this.level === 1) {
      this.labelElement.setAttribute('id', 'label_' + this.element_id);
    }

    this.labelParent = document.createElement('div');
    this.labelParent.className = this.label_parent_class;
    this.labelParent.appendChild(this.labelElement);

    var requiredElem = document.createElement('sup');
    requiredElem.className = 'required-star';
    if(!this.required){
      requiredElem.className += " hide";
    }
    requiredElem.innerText = '*';
    this.labelParent.appendChild(requiredElem);
  },

  setElementId: function(element){
    if(this.element_id)
      element.id = this.element_id;
  },

  setBusinessRulesAttr: function(options){
    var name = options.name || this.jsonData.field_name;
    var parentName = options.parentName || name;
    options.element.setAttribute('data-field-name', name);
    if(!options.onlyField){
      this.parentContainer.setAttribute('data-field-section', parentName);
      this.labelElement.setAttribute('data-field-label', name);
    }
  },

  constructLabelValue: function(jsonData, container){
    this.setParentContainer();
    this.parentContainer.classList.add(jsonData.field_type);
    this.parentContainer.classList.add('disp_ticket_field');
    if(jsonData.field_type == undefined) {
      this.parentContainer.classList.add('sub_nested_field');
      this.parentContainer.removeAttribute('id');
    }
    this.constructLabel();

    var value = this.getDisplayValue.init(jsonData);
      
    var element = document.createElement('div');
    element.className = 'display-val';
    
    if(jsonData.field_type == "custom_multi_select_dropdown" || jsonData.field_type == 'custom_multi_lookup'){
      if(value.length == 0){
        value = null; // to process existed flow
      }
      else{
        var ms_values = [],
            key = (jsonData.field_type == "custom_multi_select_dropdown") ? 'text' : 'value';
        value.forEach(function(value_obj){
          ms_values.push(value_obj[key]);
        });
        value = ms_values.join(', '); // show values as text
      }
    }

    if(["default_agent", "default_status"].includes(jsonData.field_type)){
      element.innerText = (value && value.val) ? unescapeHTMLEntities(value.val) : unescapeHTMLEntities(value);
    }
    else{
      element.innerText = (value && value.val) ? value.val : value;
    }
    element.setAttribute('data-val', value && value.optId);       // For Dynamic sections

    if(value != null) {
      this.parentContainer.appendChild(this.labelParent);
      this.parentContainer.appendChild(element)

      container ? container.appendChild(this.parentContainer) : this.container.appendChild(this.parentContainer);
      
      if(jsonData.field_type == 'nested_field' || jsonData.field_type == 'default_category') {
        var constructLabelValueHandler = this.constructLabelValue.bind(this);
        var parentContainer = this.parentContainer;
        this.jsonData.nested_ticket_fields.forEach(function(nested_field){
          constructLabelValueHandler(nested_field, parentContainer);
        });
      }
    }
  },
  constructContentField: function(construct_options) {
    if(this.jsonData.editable_in_portal){
     var className     = construct_options.class_name;
     this.setParentContainer();
     this.parentContainer.classList.add(className);
     this.parentContainer.setAttribute('data-field-section', this.jsonData.name);
     var elementContainer = document.createElement('div');
     elementContainer.className = this.element_parent_class;
     elementContainer.innerHTML = unescapeHtml(this.jsonData.field_options.content_details);
     this.parentContainer.appendChild(elementContainer);
     this.container.appendChild(this.parentContainer);
    }
  },
  constructInputField: function(construct_options) {
    var className       = construct_options.class_name;
    var inputType       = construct_options.input_type;
    var isMiniParaField = inputType === 'textarea' && this.jsonData.mini_para_field;

    this.parent_class += ' ' + className;

    if(isMiniParaField) {
      this.parent_class += ' mini-paragraph-container';
    }

    this.setParentContainer();

    this.constructLabel();
    var element = null;

    if(inputType === 'textarea') {
      element = document.createElement('textarea');
      element.setAttribute('rows', 5);
    }
    else {
      element      = document.createElement('input');
      element.type = inputType;
    }

    element.className = className;
    element.className += this.element_class;
    element.name      = this.name;

    if(this.disabled){
      element.setAttribute("readonly", true);
      element.setAttribute("aria-disabled",true);
      this.parentContainer.classList.add("disabled-field-group");
    }
    this.setElementId(element);
    this.setRequired(element);
    this.setBusinessRulesAttr({
      element: element,
      name: this.jsonData.field_name
    });

    var elementContainer = document.createElement('div');
    elementContainer.className = this.element_parent_class;
    elementContainer.appendChild(element);

    if(isMiniParaField) {
      var countElement = document.createElement('div'),
        currentCount = document.createElement('span'),
        accessibleStatusElem = document.createElement('span');

      countElement.className = 'para-count';
      currentCount.className = 'current-count';
      element.className += ' para-mini';

      currentCount.innerText = this.field_value.length;
      countElement.innerHTML = currentCount.outerHTML + ' / ' + MINI_PARA_CHAR_LIMIT;

      accessibleStatusElem.className = 'sr-only';
      accessibleStatusElem.ariaLive = 'polite';

      elementContainer.append(accessibleStatusElem, countElement);

      element.addEventListener('change', debounce(this.updateParaCharCount, 300));
      element.addEventListener('keyup', debounce(this.updateParaCharCount, 300));
    }

    if(this.jsonData.field_type === 'default_subject') {
      var subjectInfo = document.createElement('span')
      subjectInfo.className = 'subject-solution-info show-on-mobile';
      elementContainer.appendChild(subjectInfo); 
    }
    
    if(inputType !== 'checkbox'){
      element.setAttribute('autocomplete', 'off');
      element.setAttribute('placeholder', this.placeholder);
      element.value = this.field_value;
      this.parentContainer.appendChild(this.labelParent);
      this.parentContainer.appendChild(elementContainer);
    }
    else {
      element.checked = !!this.field_value;
      this.parentContainer.appendChild(elementContainer);
      this.parentContainer.appendChild(this.labelParent);
    }
    
    this.container.appendChild(this.parentContainer);
  },

  constructDateTimeField: function(){
    this.parent_class += ' date ';
    this.setParentContainer();
    this.constructLabel();

    this.placeholder = getDateFormat('datetime_placeholder').toUpperCase();

    var timeElement;
    var dateTimeBox = document.createElement('div');
    dateTimeBox.className = this.element_parent_class;
    dateTimeBox.classList.add('date-time-box');

    var element          = document.createElement('input');
    element.className    = 'hasDatePicker date';
    element.name         = this.date_name;
    element.autocomplete = 'off';

    this.setElementId(element);
    this.setRequired(element);
    this.setBusinessRulesAttr({
      element: element,
      name: this.jsonData.field_name + "_date",
      parentName: this.jsonData.field_name 
    });
    dateTimeBox.appendChild(element);
    if(this.disabled){
      element.disabled ="disabled";
      element.setAttribute("disabled", true);
      this.parentContainer.classList.add("disabled-field-group");
    }
    if(this.jsonData.field_options.date_only !== true) {         //date_only will be boolean for ticket fields and string for service catalog
      var labelId = 'label-' + this.labelElement.getAttribute('for');
      this.labelElement.id = labelId;

      // Construct Time Input
      timeElement = document.createElement('input');
      timeElement.type      = 'hidden';
      timeElement.className = 'datetimepair timepicker';
      timeElement.name      = this.time_name;
      timeElement.id        = this.element_id + '_time';
      timeElement.setAria('labelledby', labelId);
      timeElement.setAttribute('data-field-name', this.name);
      this.setBusinessRulesAttr({
        element: timeElement,
        name: this.jsonData.field_name + "_time",
        parentName: this.jsonData.field_name,
        onlyField: true
      });
      if(this.disabled){
        timeElement.disabled = "disabled";
        timeElement.setAttribute("disabled", true);
      }
      dateTimeBox.appendChild(timeElement);
      dateTimeBox.classList.add('datetimepair');
      element.classList.add('datetimepair');
    }
    
    // this.labelParent.append(label_ele);
    this.parentContainer.appendChild(this.labelParent);
    this.parentContainer.appendChild(dateTimeBox);

    this.container.appendChild(this.parentContainer);
    
    if(this.jsonData.value) {
      var givenDate;
      if(this.jsonData.field_options.date_only !== true){
        givenDate = new Date(this.jsonData.value.substr(0, this.jsonData.value.length - 6)); 
        timeElement.value = DateUtils.setTimePicker(givenDate);
      }else{
        givenDate = this.jsonData.value;
      }

      var dateValue = Date.parse(givenDate).toString(getDateFormat('datetime_placeholder').toLowerCase().replace(/m/g, 'M'));
      element.value = dateValue;
    }
    DatePicker(dateTimeBox);
  },

  // Update the department field if the required field is updated
  updateDepartment: function(departmentList) {
    var deptDropdown = document.getElementById('helpdesk_ticket_department_id');
    var deptSearchInput = jQuery(deptDropdown).parent().find('.search-select');
    var departmentId = Object.keys(departmentList).length && Object.keys(departmentList)[0];
    var departmentValue = departmentId && departmentList[departmentId];

    if(deptDropdown){
      deptDropdown.innerHTML = '';
      if(!jQuery.isEmptyObject(departmentList))
      {
        if(!FEATURES.department_search) {
          deptDropdown.removeAttribute('disabled');
          jQuery('.department-label, #helpdesk_ticket_department_id').addClass('required');
          jQuery('.department-label').next().html('*');
          var option;
          for(var dept in departmentList){
            option       = document.createElement('option');
            option.value     = dept;
            option.innerText = departmentList[dept];

            deptDropdown.appendChild(option);
          }
          deptDropdown.value = deptDropdown.querySelector('option').value;
        }
        else {
          jQuery('.department-label, #helpdesk_ticket_department_id').addClass('required');
          jQuery('.department-label').next().html('*');
          deptSearchInput.val(departmentValue);
          var powerSelect = deptSearchInput.parents('.control-element').attr('data-power-select-id');
          if(CURR_PAGE_CONTEXT.select[powerSelect]) {
            CURR_PAGE_CONTEXT.select[powerSelect].selectedOption = {
              val: departmentValue,
              text: departmentValue,
              id: departmentId,
              index: 0
            };
          }
          deptSearchInput.trigger('change');
        }
      }
      else
      {
        if(!FEATURES.department_search) {
          var option       = document.createElement('option');
          option.value     = '';
          option.innerText = '...';
          deptDropdown.appendChild(option);
          deptDropdown.value = '';
        
          deptDropdown.setAttribute('disabled', true);
          jQuery('.department-label, #helpdesk_ticket_department_id').removeClass('required');
          jQuery('.department-label').next().html('');
        }
        else {
          jQuery('.department-label, #helpdesk_ticket_department_id').removeClass('required');
          jQuery('.department-label').next().html('');
          deptSearchInput.val('');
          var powerSelect = deptSearchInput.parents('.control-element').attr('data-power-select-id');
          if(CURR_PAGE_CONTEXT.select[powerSelect]) {
            CURR_PAGE_CONTEXT.select[powerSelect].selectedOption = {
              val: '',
              text: '',
              id: '',
              index: 0
            };
          }
          deptSearchInput.trigger('change');
        }
      }
      deptDropdown.dispatchEvent(new Event('change'));
    }
  },

  // Requester Field Constrcutor
  // Refer requester_field.js
  constructDefaultRequester: function(){
    new requesterFieldBuilder({
      container          : jQuery(this.container),
      feed_json          : this.jsonData,
      reqInputId         : 'helpdesk_ticket_email',
      reqInputClass      : 'required email',
      reqInputName       : 'helpdesk_ticket[email]',
      reqNameInputName   : 'helpdesk_ticket[name]',
      callbackDepartment : this.updateDepartment.bind(this),
      workspaceId        : this.custom_options.workspaceId,
      callbackRequesterChange: this.custom_options.callbackRequesterChange
    })
    this.parentContainer = jQuery('.default_requester');

    if(this.jsonData.workspace_id){
      this.parentContainer.addClass('global-field');
      this.parentContainer.attr('data-workspace-id', this.jsonData.workspace_id)
    }
  },

  // For all default and custom dropdowns
  // Also initialised the nested fields if necessary
  constructDropdownField: function(options){
    this.parent_class += ' dropdown ';
    this.setParentContainer();
    this.constructLabel(this.jsonData);
    var lookupLocations = this.custom_options.location_lf_options, 
        location_data_source = '1';

    var is_multiselect_field = this.jsonData.field_type === "custom_multi_select_dropdown" || this.jsonData.field_type === 'custom_multi_lookup';

    this.parentContainer.classList.add(this.jsonData.field_type);

    var element = document.createElement('select');
    element.className = this.element_class;
    element.name      = this.name;
    element.setAttribute('data-validate', true);
    if(this.disabled){
      element.setAttribute("disabled","disabled" );
      element.setAttribute("aria-disabled", true);
      this.parentContainer.classList.add("disabled-field-group");
    }

    if(is_multiselect_field){
      var selected_values = [];
      element.setAttribute("multiple", "multiple");
    }

    this.setElementId(element);
    this.setRequired(element);
    this.setBusinessRulesAttr({
      element: element,
      name: this.level > 1 ? this.jsonData.parent_name + "_level_" + this.level : ""
    });

    var choices = this.jsonData.choices || [];
    var nestedTypes = ['nested_field', 'default_category', 'sub_category', 'item_category'];
    if (this.isLookupField(this) && this.jsonData.field_options.data_source !== location_data_source) {
      element.append("<option >" + I18n.t("js_translations.lookup_fields.select_txt") + " " + this.jsonData.label + "</option>")
    }

    if (typeof (lookupLocations) !== 'undefined' && this.jsonData.field_options && this.jsonData.field_options.data_source && typeof (this.jsonData.field_options.data_source) !== 'undefined' && this.jsonData.field_options.data_source !== location_data_source) {
      this.constructSearchField();
      return false;
    }

    if(this.dropdown_blank && !is_multiselect_field){
      var blankOption       = document.createElement('option');
      blankOption.value     = '';
      blankOption.innerText = '...';
      element.appendChild(blankOption);
    }

    if (this.jsonData.field_type === 'default_workspace') {
      jQuery(element).append(PARTIALS.workspace_dropdown_choices({ choices: choices }));
    } else if(nestedTypes.includes(this.jsonData.field_type)){
      choices.forEach(function(choice){
        var opt       = document.createElement('option');
        opt.value     = choice[0];
        opt.innerHTML = choice[1];
        opt.setAttribute('data-display-id', choice[3]);

        element.appendChild(opt);
      });
    }

    else{
      if(this.jsonData.field_type == 'default_status'){
        choices.forEach(function(choice){
          var opt       = document.createElement('option');
          opt.value     = choice.status_id;
          opt.innerHTML = choice.customer_display_name;

          element.appendChild(opt);
        });
      }
      else if(this.jsonData.default){
        choices.forEach(function(choice){
          var opt       = document.createElement('option');
          opt.value     = choice[1];
          opt.innerHTML = choice[0];

          element.appendChild(opt);
        });
      }
      else{
        if(is_multiselect_field){
          jQuery.each(this.jsonData.value, function(){
            selected_values.push(this.id);
          });
        }
        choices.forEach(function(choice){
          if (typeof choice[0] !== 'undefined') {
            var opt       = document.createElement('option');
            opt.value     = choice[0];
            opt.innerHTML = choice[1];
            opt.setAttribute('data-option-id', choice[2]);    // data-option-id is used for dynamic sections identifications
            opt.setAttribute('data-display-id', is_multiselect_field ? choice[0] : choice[3]);    // data-option-id is used for dynamic sections identifications

            if(is_multiselect_field && selected_values.includes(choice[0])){
              opt.setAttribute('selected', true);
            }
            element.appendChild(opt);
          }
        });
      }
    }



    if (lookupLocations && this.jsonData.field_options && this.jsonData.field_options.data_source === location_data_source) {
      var NestedLevelOptions = "";
      function fetchLevel(lookupLocations) {
        lookupLocations.forEach(function (location, k) {
          var locationOpt = document.createElement('option');
          locationOpt.value = location.metadata.id;
          locationOpt.innerText = location.metadata.name;
          locationOpt.classList.add('level' + location.metadata.level)
          if(is_multiselect_field && selected_values.includes(location.metadata.id)){
            locationOpt.setAttribute('selected', true);
          }
          element.appendChild(locationOpt);
          if (typeof (location.children) !== 'undefined') {
            fetchLevel(location.children)
          }
        })
      }
      fetchLevel(lookupLocations);
    }

 
    this.parentContainer.appendChild(this.labelParent);
    this.parentContainer.appendChild(element);
    
    if(this.jsonData.field_options && this.jsonData.field_options.nested_child_section == true){
      this.parentContainer.style.display = 'none';         //Not adding hide class due to conflict with nested_select_tag js
    }

    if(this.level === 2 || this.level === 3)
      this.parentContainer.classList.add('level' + this.level);
      
    this.container.appendChild(this.parentContainer);
    //Updating department initially based on the requester if requester is not part of any departments
    if (this.jsonData.field_type == 'default_department' && USER_INFO && USER_INFO.departments && !USER_INFO.departments.length){
      this.updateDepartment({});
    }

    var new_level = this.level - 1;

    // NESTED CODE
    var power_select_config = {el: element, className: this.element_parent_class};
    if(is_multiselect_field){
      power_select_config['valueList'] = selected_values;
    }

    if (this.jsonData.field_type === 'default_workspace') {
      power_select_config['optionTemplate'] = 'workspace_logo';
      power_select_config['selectedOptionTemplate'] = 'workspace_logo';
      power_select_config['setTemplateData'] = function(optObj, domOpt, selectedTemplate) {
        optObj['logo_cls'] = 'small-drop';
        if (selectedTemplate && domOpt.val) {
          var selectedOption = document.querySelector('[name="helpdesk_ticket[workspace_id]"] option[value="' + domOpt.val + '"]');
          optObj['name'] = domOpt.text;
          optObj['workspace_logo'] = selectedOption.dataset.logoPresent === 'true' && selectedOption.dataset.logoUrl;
          optObj['preferences'] = { logo_id: selectedOption.dataset.logoId, logo_icon: selectedOption.dataset.logoIcon };
        } else if (domOpt.dataset) {
          optObj['name'] = optObj.text;
          optObj['workspace_logo'] = domOpt.dataset.logoPresent === 'true' && domOpt.dataset.logoUrl;
          optObj['preferences'] = { logo_id: domOpt.dataset.logoId, logo_icon: domOpt.dataset.logoIcon };
        }
      };
    }

    if (this.dropdown_disabled) {
      element.setAttribute('disabled', true);
    }

    // Keep a config-level fallback for callers where the select may still hold the blank option at init;
    // PowerSelect uses this value to retain/render the current selection reliably.
    if (this.jsonData.value != null && this.jsonData.value !== '') {
      power_select_config['value'] = this.jsonData.value;
    }
    new PowerSelect(power_select_config);
    if( (this.jsonData.field_type  === 'nested_field' || this.jsonData.field_type === 'default_category') && this.level === 1) {
      this.parentContainer.classList.add('nested_field');
      this.parentContainer.setAttribute('role', 'group');
      this.parentContainer.setAttribute('aria-labelledby', 'label_' + this.element_id);
      this.constructNestedFields(new_level, choices, element);
    }

    if(this.jsonData.field_type === 'custom_lookup' &&  this.jsonData.value){
      this.jsonData.value = this.jsonData.value.id;
    }
    
    if((this.jsonData.field_type != 'default_category' && this.jsonData.field_type != 'nested_field') && this.jsonData.value) {
      jQuery(element).val(this.jsonData.value).trigger('change',true);
    }
  },

  
  //For Department Search and lookup Fields
  constructSearchField: function() {
    this.parent_class += ' dropdown ';
    this.setParentContainer();
    this.constructLabel(this.jsonData);

    this.parentContainer.classList.add(this.jsonData.field_type, 'autocomplete_dropdown');
    var element = document.createElement('div');
    var maskElement = document.createElement('input');
    var clearButton = document.createElement('button');
    maskElement.className = "autocomplete-mask-element";
    maskElement.setAttribute('type', 'hidden');
    maskElement.setAttribute('data-validate', true);
    maskElement.name = this.name;
    clearButton.setAttribute('type', 'button');
    clearButton.className = 'lookup-field-clear';
    clearButton.innerHTML = I18n.t("portal.common.clear");
    this.setElementId(maskElement);
    this.setRequired(maskElement);
    this.setBusinessRulesAttr({
      element: element,
      name: this.jsonData.field_name
    });
    element.className = this.element_parent_class;
    element.appendChild(maskElement);
      if(this.jsonData.field_type === "custom_multi_lookup"){
      var multi_element = document.createElement('div');
      multi_element.setAttribute('id', "multi-lookup-dropdown_"+this.jsonData.name)
      element.append(multi_element);
    }
    this.parentContainer.appendChild(this.labelParent);
    this.parentContainer.appendChild(element);
    if(this.jsonData.field_type !== 'custom_multi_lookup'){
      this.parentContainer.appendChild(clearButton);
    }
    this.container.appendChild(this.parentContainer);

    var self = this, location_data_source = '1',
        selected_values = [], selected_ids = [];
    var emailField = document.getElementsByName('helpdesk_ticket[email]');

    function addConditionsInQueryHash() {
      var ticketFormJsonData = {}, conditionAddedInFields ={}, ticketFormCustomFields ={},fieldConditions;
        if(self.jsonData.field_options.bo_id) {
            var newTicketForm = jQuery('#new-ticket-form');
            var FormFieldExternal = ['email', 'subject']
            ticketFormJsonData = (newTicketForm.length ? newTicketForm : jQuery('#ticket-update-form')).serializeJSON();
            ticketFormJsonData = ticketFormJsonData.helpdesk_ticket;
            ticketFormCustomFields = ticketFormJsonData.custom_field;
            fieldConditions = self.jsonData.field_options.conditions;
            fieldConditions.forEach( (field) => {
              if (ticketFormJsonData[field]) {
                conditionAddedInFields[`field_hash[${field}]`] = ticketFormJsonData[field]
              } else if(ticketFormCustomFields[field]) {
                conditionAddedInFields[`field_hash[${field}]`] = ticketFormCustomFields[field]
              } else if(FormFieldExternal.includes(field) && self.ticketFieldValues[field === 'email' ? 'requester_email': field]) {
                /**
                 * This block exclusively handles ticket updates
                 * As the form lacks requester/subject information, if there are any conditions in the custom object lookup, this block is necessary to display the correct custom object.
                 */
                conditionAddedInFields[`field_hash[${field}]`] = self.ticketFieldValues[ field === 'email' ? 'requester_email': field];
              }
            });
        }
        return conditionAddedInFields;
    }
    function getRequestObj(term) {
      if (self.isLookupField(self)) {
        var requestObj = {
          q: term,
          field_name: self.jsonData.name,
          module: 'ticket'
        };

        if(FEATURES.msp && self.custom_options.workspaceId) {
          if(self.jsonData.field_options && self.jsonData.field_options.data_source != '6'){ // 6 is the data source for department lookup
            requestObj.belongs_to_workspace_id = self.custom_options.workspaceId;
          }else{
            requestObj.workspace_id = self.custom_options.workspaceId;
          }
        }
        else {
          requestObj.workspace_id = self.jsonData.workspace_id;
        }

        return Object.assign({}, requestObj, addConditionsInQueryHash());
       }
       else{
        var obj = {
          v: term,
          user_id:  self.custom_options.requester_id || 0,
          email_id: ((emailField != undefined) &&
                    (emailField.length > 0)) ?
                    emailField[0].value : ''
        };
        if(self.custom_options.workspaceId) {
          obj.workspace_id = self.custom_options.workspaceId;
        }
        return obj;
      }
    }
    function lookupOptionsResult(result) {
        var asset_lookup_text = "<div>"+result.value+" <div class='asset-look-up-value'><label>"+I18n.t("portal.catalog.asset_tag")+" :</label> <span>"+(result.asset_tag  || '-')+"</span> <label> "+ I18n.t("portal.catalog.serial_number")+ " :</label> <span>"+(result.serial_number || '-')+"</span></div></div>";
        result['text'] = (result['serial_number'] || result['asset_tag']) ?  asset_lookup_text : escapeHtml(result['value']);
        result['val'] = result['value'];
        result['displayText'] = result.value;
        delete result['value'];
        return result;
    }
    var autoCompleteOptions = {
      placeholder: I18n.t("portal.catalog_item.search_placeholder", {min_char: 2}) ,
      minCharToSearch: 2,
      ajax: {
        url: self.isLookupField(self) ? '/lookup_choices' : PAGE_URLS.ticket_show + 'autocomplete_for_requesters',
        method: 'GET',
        data: function (term) {
          return getRequestObj(term)
        }
      },
      addFreeText: false
    };

    if(self.jsonData.field_type === 'custom_lookup'){
      if (self.jsonData.field_options.bo_id) {
        // is a custom object lookup field
        autoCompleteOptions.placeholder = I18n.t("portal.assets.search");
        autoCompleteOptions.minCharToSearch = 0;
        autoCompleteOptions.preFetchOptions = true;
      }
      autoCompleteOptions.escapeMarkup = true;
      autoCompleteOptions.customLookup = this.jsonData.field_options.data_source.includes('bo_');
    }
    autoCompleteOptions.templateData = function (data) {
      // utility for undefined/null/length empty check
      var isNull = function(item){
        return (typeof (item) == "undefined" || item == null);
      };
      var isEmpty = function(obj){
        return (isNull(obj) || Object.keys(obj).length == 0)
      };
      function BRPopulateUtil(brExecutor, fieldName){
        this.isEnabled = !isEmpty(brExecutor) && !isEmpty(brExecutor.fieldStates) && !isEmpty(brExecutor.fieldStates[fieldName]) && (!isEmpty(brExecutor.fieldStates[fieldName]["populate"]) || !isEmpty(brExecutor.fieldStates[fieldName]["remove"]));
        this.brExecutor = brExecutor;
        this.init = function(){
          if(this.isEnabled){
            this.populateOptionsList = this.brExecutor.fieldStates[fieldName]["populate"] || [];
            this.removeOptionsList = this.brExecutor.fieldStates[fieldName]["remove"] || [];
          }
        }
        this.init();
        this.isValidChoice = function(id){
          if (id != ""){
            if (!isEmpty(this.populateOptionsList) && !this.populateOptionsList.includes(id)){
              return false;
            } else if (!isEmpty(this.removeOptionsList) && this.removeOptionsList.includes(id)){
              return false;
            }
          }
          return true;
        }
      }

      var brUtilObj = new BRPopulateUtil(businessRulesFormValidator, "department_id");
      if(self.jsonData.field_type === 'custom_lookup' || self.jsonData.type === "custom_multi_lookup"){
            var filteredData = data.results;
            if(window.businessRulesFormValidator) {
               filteredData = businessRulesFormValidator.applyPopulateRemoveOnAjaxResponse(self.jsonData.name, data.results);
            }
            return filteredData.map(function (result) {
                return lookupOptionsResult(result);
           });
        }
      else{
        return data.results.map(function (result) {
            if (brUtilObj.isEnabled && !brUtilObj.isValidChoice(result.id)){
              return null;
            }
            result['text'] = result['value'];
            result['val'] = result['value'];
            result['value'] = null;
            return result;
        });
    }
  }

   if(this.jsonData.value) {
      var valueObj = this.getDisplayValue.init(this.jsonData);
      if(this.jsonData.field_type == 'custom_multi_lookup'){
        var ms_values = [];
        this.jsonData.value.forEach(function(value_obj){
          ms_values.push(value_obj.id);
        });
          autoCompleteOptions.value = ms_values;
          maskElement.value =  ms_values.join(', ');
      }
      else{
        if(valueObj['val'] !== undefined){
          autoCompleteOptions.value = valueObj && valueObj['val'];
        }
        else{
           clearButton.classList.add('hide');
        }
        maskElement.value =  this.jsonData.value || '';
     }
    }
    else {
      clearButton.classList.add('hide');
    }
      
    if(this.jsonData.field_type === "custom_multi_lookup" && !(this.jsonData.field_options && this.jsonData.field_options.data_source === location_data_source)){
      var remoteMultiLookupOptions = {
        el: document.getElementById("multi-lookup-dropdown_"+this.jsonData.name),
        multiselect: true,
        addFreeText: false,
        getOptIDs: true,
        placeholder: I18n.t("portal.catalog_item.search_placeholder", {min_char: 2}),
        escapeMarkup: true,
        minCharToSearch: 2,
        customLookup: this.jsonData.field_options.data_source.includes('bo_'),
        ajax: {
              url: '/lookup_choices',
              method: 'GET',
              data: function (term) {
                  return getRequestObj(term)
              }
          },
          templateData: function(data){
            var filteredData = data.results;
            if(window.businessRulesFormValidator) {
               filteredData = businessRulesFormValidator.applyPopulateRemoveOnAjaxResponse(self.jsonData.name, data.results);
            }
            return filteredData.map(function (result) {
              return lookupOptionsResult(result);
                
            });
          }
      };
      jQuery.each(this.jsonData.value, function(){
            selected_values.push(this.value);
            selected_ids.push(this.id);
      });
      remoteMultiLookupOptions.escapeMarkup = true;
      remoteMultiLookupOptions.valueList = selected_values;
      jQuery(element).powerselect(remoteMultiLookupOptions);
      jQuery(element).powerselect().idValues = selected_ids;
      jQuery(maskElement).attr('type', 'text').addClass('hide');
    }
    else{
      jQuery(element).powerselect(autoCompleteOptions);
    }

    jQuery(element).on('change update', function () {
      var el = jQuery(this),
          updateMaskEle = el.find('input.autocomplete-mask-element');
      var is_multi_lookup = el.closest('.custom_multi_lookup').length;
      var capturedValue = el.powerselect('value') && el.powerselect('value').id;
      if(is_multi_lookup){
        capturedValue = el.powerselect('value');
      }
      updateMaskEle.val(capturedValue);
      el.find('.autocomplete-mask-element').valid();

      capturedValue && jQuery(clearButton).removeClass('hide');
    });
    
    jQuery(clearButton).on('click', function(event) {
      event.preventDefault();
      const ele = jQuery(this).parent().find('.control-element')
      ele.powerselect('clear');
      ele.find('.search-select, .autocomplete-mask-element').val('');
      ele.find('input.autocomplete-mask-element').valid();
      jQuery(this).addClass('hide');    
    });
  },


  /*
   * initValues for nested_select_tag. Reads only jsonData: parent/child values are merged onto the field
   * payload before render (see ticket_update.processData for edit). New-ticket fields use API defaults on jsonData.
   */
  getNestedInitValues: function() {
    var nested = this.jsonData.nested_ticket_fields;
    if (!nested || !Array.isArray(nested) || nested.length < 2) { return {}; }
    return {
      category_val: this.jsonData.value,
      subcategory_val: nested[0].value,
      item_val: nested[1].value
    };
  },

  /*
    Nested Field contructor - Loop which constructs options and
    Calls the TicketFieldsBuilder with the new options and container as the parentContainer
  */
  constructNestedFields: function(new_level, choices, element) {
    var len = (this.jsonData.nested_ticket_fields != undefined)? (this.nested_levels(choices) / 2) - 1 : 0;
    var parentContainer = this.parentContainer;
    while(new_level < len){
      var new_dep_options          = jQuery.extend(true, {}, this.custom_options);
      new_dep_options.parent_field = element;
      new_dep_options.level        = new_level + 2;
      new_dep_options.container    = parentContainer;

      var newLevelData = this.jsonData.nested_ticket_fields[new_level];

      newLevelData.required_in_portal = this.jsonData.required_in_portal;
      newLevelData.default            = this.jsonData.default;
      newLevelData.id                 = newLevelData.name;
      newLevelData.editable_in_portal = this.jsonData.editable_in_portal;
      newLevelData.nested_choices     = [];
      newLevelData.field_options      = {};

      newLevelData.field_options['nested_child_section'] = this.jsonData.field_options && this.jsonData.field_options.section;
      newLevelData.field_options['section']              = this.jsonData.field_options && this.jsonData.field_options.section;
      
      if(this.jsonData.field_type == 'default_category') {
        newLevelData.field_type = (new_level == 0) ? 'sub_category' : 'item_category';
      }
      else
        newLevelData.field_type = 'nested_field';
      
      this.jsonData.nested_ticket_fields[new_level] = newLevelData;
      var field = new TicketFieldsBuilder(this.jsonData.nested_ticket_fields[new_level], new_dep_options);
      parentContainer = field.parentContainer;
      new_level++;
    }

    jQuery(element).nested_select_tag({
      initValues       : this.getNestedInitValues(),
      data_tree        : choices,
      subcategory_id   : this.jsonData.nested_ticket_fields[0].name,
      item_id          : this.jsonData.nested_ticket_fields[1] && this.jsonData.nested_ticket_fields[1].name,
      disable_children : true,
      include_blank    : '...',
      selected         : null,
      pl_value_id      : null
    });

    if(this.jsonData.value) {
      jQuery(element).val(this.jsonData.value).trigger('change',true);
      this.jsonData.nested_ticket_fields.forEach(function(nested_field) {
        var namePrefix = (nested_field.field_type === 'nested_field') ? 'custom_field][' : '';
        jQuery('[name="helpdesk_ticket[' + namePrefix + nested_field.name + ']"]').val(nested_field.value).trigger('change',true);
      });
    }
  },

  nested_levels: function(choices) {
    return Array.isArray(choices) ? 1 + Math.max.apply(null, choices.map(function(choice) {
      return this.nested_levels(choice);
    }, this)) : 0;
  },

  /*
    Ticket Details Part
     - When the requester has access to view the field but do not have access to edit it,
     we will display the value as plain text.
     - JSON Object of functions
  */
  getDisplayValue: {
    default_status: function() {
      var statusValue = this.jsonData.value;
      var choice = this.jsonData.choices.filter(function(ch){
        return ch.status_id === statusValue;
      });

      return choice.length && choice[0].customer_display_name;
    },

    custom_date: function() {
      if(this.jsonData.field_options.date_only)
        return getFormatedDate({
          datetime: this.jsonData.value, 
          formatType: 'dateTimeWithoutSecsAt',
          showTime: false
        });
      else
        return getFormatedDate({
          datetime: this.jsonData.value, 
          formatType: 'dateTimeWithoutSecsAt',
          showTime: true
        });
    },

    custom_checkbox: function() {
      return I18n.t('js_translations.conversational_ui.tickets.checkbox_' + (this.jsonData.value || 'false') );
    },

    custom_dropdown: function() {
      if(this.jsonData.choices && this.jsonData.choices.length) {
        var choiceValue = this.jsonData.value;
        var value = this.jsonData['choices'].filter(function(choice) { return choice[1] == choiceValue });
        return (value != undefined && value.length == 1)?{val: value[0][0], optId: value[0][2]}:null;
      } else if(this.jsonData.dom_type == 'dropdown_blank') {   // If no choices available, then the dropdown value should be null
        return null;
      }
    },

    custom_lookup: function(){
      if(this.jsonData.value){
        var selected_values = this.jsonData.value;
        selected_values['val'] = selected_values.value;
        this.jsonData.value = this.jsonData.value.id
        return selected_values;
      }
    },

    default: function() {
      var dropdown_fields = ['default_urgency', 'default_impact', 'default_priority', 'default_group', 'default_agent', 'default_department'];
      if(dropdown_fields.indexOf(this.jsonData.field_type) >= 0)
        return this.custom_dropdown();
      else 
        return this.jsonData.value
    },

    init: function(jsonData) {
      this.jsonData = jsonData;
      if(typeof this[this.jsonData.field_type] == 'function')
        return this[this.jsonData.field_type]()
      else
        return this.default();
    },
  },

  isLookupField: function(el){
    return el.jsonData.field_type === 'custom_lookup' || el.jsonData.field_type === "custom_multi_lookup";
  },

  // Count handler for mini paragraphs
  updateParaCharCount: function(event) {
    var inputElem = event.target;
    var usedCharCount = inputElem.value.length;
    var accessibleStatusElem = inputElem.parentElement.querySelector('.sr-only');
    
    inputElem.parentElement.querySelector('.current-count').innerText = usedCharCount;

    accessibleStatusElem.innerText = I18n.t('portal.common.char_used_x_of_y', {count: usedCharCount, limit: MINI_PARA_CHAR_LIMIT});
  }
};

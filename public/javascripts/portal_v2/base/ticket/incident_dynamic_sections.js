var incidentDynamicSections = function(options) {
  
  this.fieldsData = options.fieldsData;
  this.sections   = options.sections;
  this.container  = options.container;
  this.isEdit     = options.isEdit || false;
  this.businessRules = options.businessRules;
  this.location_lf_options = options.location_lf_options;
  this.ticketFieldValues = options.ticketFieldValues;

  this.mapParentChildSection();
  this.attachParentEvent();
}

/*
  <parent_field_id?> : {
    <picklist_id(option_id)> : [
      <section_child_field_ids>
    ]
  };

  Eg: 
  12: {
    2 : [
      13, 14
    ]
  }
*/

incidentDynamicSections.prototype.mapParentChildSection = function() {
  var section_map = {}, parent, filteredField;
  var filterFieldById = this.filterFieldById.bind(this);
  this.sections.forEach(function(section) {
    // Constructing ParentId Mapping
    if(section_map[section.parent_ticket_field_id] === undefined)
      section_map[section.parent_ticket_field_id] = {};

    parent = section_map[section.parent_ticket_field_id];
    // Constructing Value / picklist Mapping
    section.picklist_ids.forEach(function(pickList) {
      if(parent[pickList.picklist_value_id] === undefined) {
        parent[pickList.picklist_value_id] = new Array();
      }

      // Child to Parent and Option value mapping
      section.section_fields.forEach(function(childField) {
        filteredField = filterFieldById(childField.ticket_field_id);
        if(filteredField) parent[pickList.picklist_value_id].push(filteredField);
      });
    })
  });

  this.sectionMap = section_map;
};

incidentDynamicSections.prototype.filterFieldById = function(id) {
  return this.fieldsData.filter(function(field) {
    return field.id == id;
  })[0];
};

incidentDynamicSections.prototype.renderSectionContainer = function(parentId) {
  
  var parentField = this.container.querySelector('[data-field-id="' + parentId + '"]');

  var fieldsContainer       = document.createElement('div');
  fieldsContainer.className = 'dynamic-section-container';
  fieldsContainer.setAttribute('data-parent', parentId);

  if(parentField)
    jQuery(parentField).append(fieldsContainer);
};

incidentDynamicSections.prototype.attachParentEvent = function() {
  this.showRealtedChildHandler = this.showRelatedChild.bind(this);
  for (var parentId in this.sectionMap) {
    if(this.sectionMap.hasOwnProperty(parentId)) {
      var parent = this.container.querySelector('[data-field-id="' + parentId + '"] select')
      var displayVal = this.container.querySelector('[data-field-id="' + parentId + '"] .display-val');
      
      this.renderSectionContainer(parentId);
      // If the dynamic section is not visible for the parent but the child items are visible.
      if(parent) {
        parent.addEventListener('change', this.showRealtedChildHandler, true);
        if(this.isEdit) {
          parent.setAttribute('data-val', parent.value);
          this.showRelatedChild({currentTarget: parent}); // Calling the function directly to avoid triggering change in powerselect
        }
      }
      // On ticket updates, if the parent is not editable, but the child are editable
      else if(this.isEdit && displayVal && displayVal.getAttribute('data-val')) {
        this.showRealtedChildHandler({
          currentTarget : displayVal,
          displayOnly   : true
        });
      }
    }
  }
}

incidentDynamicSections.prototype.showRelatedChild = function(ev) {
  var self = this;
  var parent = ev.currentTarget;
  
  var parentId = parseInt(parent.closest('[data-field-id]').getAttribute('data-field-id'));
  var valId = (ev.displayOnly) ? parent.getAttribute('data-val') : parseInt(parent.querySelector('option[value="' + parent.value + '"]').getAttribute('data-option-id'));

  var sectionFields = this.sectionMap[parentId][valId];
  var sectionContainer = this.container.querySelector('.dynamic-section-container[data-parent="' + parentId + '"]');
  sectionContainer.innerHTML = '';

  if(sectionFields && sectionFields.length) {
    var isEdit = this.isEdit;
    var field_options = {
      "parent_class"         : "ticket-field",
      "container"            : sectionContainer,
      "enabled"              : true,
      "dropdown_blank"       : true,
      "location_lf_options"  : this.location_lf_options
    };
    
    sectionFields.forEach(function(field) {
      if(!(!field.editable_in_portal && isEdit && parent.getAttribute('data-val') !== parent.value))    // Verify & not render read only field in child field (unless it is already selected)
        TicketFieldsBuilder(field,field_options, self.ticketFieldValues);
    });
    if(this.businessRules) {
      this.businessRules.startValidatorWithContainer('.dynamic-section-container');
    }
  }
}
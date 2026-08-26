var ticketUpdate = function(ctx, data) {
  this.ticketData = data;
  this.ctx = ctx;

  this.form = document.getElementById('ticket-update-form');
  this.fieldsContainer = document.getElementById('ticket-fields-container');
  this.edit = true;
  this.formDataBeforeUpdate = {};
  this.processData();
  this.addWorkspaceField(this.ticketData);
  this.renderForm(this.ticketData);
}

ticketUpdate.prototype = Object.create(ticketForm.prototype);

Object.assign(ticketUpdate.prototype, {

  processData: function() {
    var ticketData = this.ticketData;
    
    // ticket should not be editable for sharer, if he is not having accesss to ticket without share
    var canEditSharedTicketFields = TEMP_FLAGS.agent_ticket_sharing ? (ticketData.ticket.is_accessible_without_share) : true;
    
    this.ticketData.ticket_fields.forEach(function(field) {
      // Render fields in non editable mode in case
      // ticket is archived, or
      // ticket is shared to the user, who is not having accesss to ticket without share
      if(ticketData.ticket.archived || !canEditSharedTicketFields) {
        field.editable_in_portal = false;
      }
      if(field.field_type === 'nested_field') {
        var customField = ticketData.ticket.custom_field;
        if (customField && (field.value === undefined || field.value === null) &&
            customField[field.name] !== undefined && customField[field.name] !== null) {
          field.value = customField[field.name];
        }
        field.nested_ticket_fields.forEach(function(nested_field) {
          if(ticketData.ticket.custom_field[nested_field.name])
            nested_field.value = ticketData.ticket.custom_field[nested_field.name];
        });
      } 
      else if(field.field_type === 'default_category') {
        var ticket = ticketData.ticket;
        if ((field.value === undefined || field.value === null) &&
            ticket.category !== undefined && ticket.category !== null) {
          field.value = ticket.category;
        }
        field.nested_ticket_fields.forEach(function(nested_field) {
          if (ticket[nested_field.name] !== undefined && ticket[nested_field.name] !== null) {
              nested_field.value = ticket[nested_field.name];
          }
        });
      }
    });
  },

  afterFormRender: function() {
    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: this.ctx,
        page: PAGE_NAME[this.ctx.routePath],
        data: this.ticketData
      }
    });
    this.fieldsContainer.childElementCount || (document.getElementById("ticket-fields-update").style.display = "none");
    document.querySelectorAll('#ticket-update-form [name]').forEach(function(elem) {
      this.formDataBeforeUpdate[elem.name] = elem.value;
    }.bind(this));
  },
  
  //Configuration Data for Business Rules
  getConfigsForBusinessRules: function(){
    return {formSelector: '#ticket-update-form', submitSelector: '#btn-submit', moduleName: 'helpdesk_ticket', form_type: 'edit_form', current_ticket: this.ticketData.ticket};
  },

  removeSubmitButton: function() {
    var submitBtn = document.getElementById('btn-submit');

    //For global fields we are having disabled with control element but for ws specific field we need to check with disabled-field-group class
    var isAllFieldsDisabled = this.fieldsContainer.querySelectorAll('#ticket-fields-container fieldset .control-element.disabled, #ticket-fields-container fieldset.disabled-field-group .control-element:not(.disabled)').length === 
                              this.fieldsContainer.querySelectorAll('#ticket-fields-container fieldset .control-element').length;
    if(submitBtn && (this.fieldsContainer.querySelector('.control-element') == null || isAllFieldsDisabled)) {
      submitBtn.remove();
    }
  },

  updateResponse: function () {
    new FSToastr({
      message: I18n.t('portal.message.ticket_details_update'),
      type: 'success'
    }, true, true);
    ticketShow(this.ctx);
  },

  getFormData: function(formData) {
    if(TEMP_FLAGS.skip_portal_update_fields_filter){
      return formData;
    }

    var isDateField = function(fieldName) { return fieldName.endsWith("_date]") };
    var isTimeField = function(fieldName) { return fieldName.endsWith("_time]") };
    var isDateTimeField = function(fieldName) { return isDateField(fieldName) || isTimeField(fieldName) };
  
    // Map of field name -> { name, value } for date and time fields only (before filter).
    var dateTimeMap = {};
    formData.forEach(function(field) {
      if (field.name && isDateTimeField(field.name)) {
        dateTimeMap[field.name] = { name: field.name, value: field.value };
      }
    });

    // Skip field updates if values before and after remain unchanged.
    formData = formData.filter(function(field) {
      return !(this.formDataBeforeUpdate.hasOwnProperty(field.name) && this.formDataBeforeUpdate[field.name] === field.value)
    }.bind(this));

  	// Add the counter part of the date and time fields.
	  var toAdd = [];
	  formData.forEach(function(field) {
		  if (!field.name || !isDateTimeField(field.name)) return;
		  var counterPartName = field.name.slice(0, -6) + (isDateField(field.name) ? "_time]" : "_date]");
		  dateTimeMap[counterPartName] && toAdd.push(dateTimeMap[counterPartName]);
	  });
	  formData = formData.concat(toAdd);

	  return formData;
  },

  submit: function() {
    var ctx = this.ctx, inputForChckBox;
    var form = this.form, self = this;

    form.querySelectorAll('input[type="checkbox"]').forEach(function(chckBox) {
      inputForChckBox = document.createElement('input');
      inputForChckBox.type = 'hidden';
      inputForChckBox.name = chckBox.name;
      inputForChckBox.value = chckBox.checked ? 1 : 0;

      form.appendChild(inputForChckBox);
    });
    
    var formData = $('#ticket-update-form').find(':not(select[multiple])').serializeArray();
    $('#ticket-update-form select[multiple]').each(function(){
      formData.push({
                  'name': jQuery(this).attr('name'),
                  'value': jQuery(this).powerselect('value')
                });
    });

    formData = this.getFormData(formData);

    if(!TEMP_FLAGS.skip_portal_update_fields_filter){
      if (!formData.length) {
        return this.updateResponse();
      }
    }

    document.getElementById('btn-submit').setAttribute('disabled', true);
    var ticketPost = performServerCall({
      url: '/support/v2/tickets/' + ctx.params.ticketId,
      method: 'PUT',
      data: formData
    });

    ticketPost.then(function(data) {
      self.updateResponse();
    });

    ticketPost.catch(function(err) {
      var errorResponse = err.responseJSON.error, errMsg = '';

      if(errorResponse) {
        self.ticket_fields.each(function(field) {
          if(field.name in errorResponse) {
            errMsg +='<div>' + I18n.t('portal.message.content_invalid', { content: field.label })+ '</div>';
          }
        })
      } else {
        errMsg = I18n.t('portal.common.something_went_wrong');
      }
      document.getElementById('btn-submit').removeAttribute('disabled');
      new FSToastr({
        message: errMsg, 
        type: 'error'
      }, true, true);
    });
  }
});

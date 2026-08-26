var ticketExport = function(ctx, triggerElement) {
  this.ticketsWorkspaces = ctx.ticketsWorkspaces;
  this.ticketParams = ctx.ticketParams;
  this.triggerElement = triggerElement;
  this.DATE_FILTER = [{
      id: 30, text: I18n.t('portal.tickets.export_ticket.thirty_days')
    }, {
      id: 7, text: I18n.t('portal.tickets.export_ticket.seven_days')
    }, {
      id: 1, text: I18n.t('portal.tickets.export_ticket.twenty_four')
    }, {
      id: 4, text: I18n.t('portal.tickets.export_ticket.custom_filter')
  }];
  this.workspaceFields = {};
}

ticketExport.prototype = {
  init: function() {
    if (PORTAL.workspace_data.export_ticket_workspace_fields) {
      this.showEsmModal({ multi_ws_mode: true, workspaces: this.ticketsWorkspaces, workspaceNameMap: PORTAL.workspace_data.workspace_name_map, dateFilter: this.DATE_FILTER });
    } else {
      var workspace = WORKSPACE_IDS['primary_workspace'];
      this.openModal(workspace, this.showEsmModal.bind(this));
    }
  },

  openModal: function(workspace, callbackFn) {
    if (this.workspaceFields[workspace]) return callbackFn({ fields: this.workspaceFields[workspace], workspaceId: workspace, dateFilter: this.DATE_FILTER });
    performServerCall({
      url: API_URLS.ticket.configureExport + '?workspace_id=' + workspace,
      type: 'GET'
    }).then(function (fields) {
      this.workspaceFields[workspace] = fields;
      callbackFn({ fields: fields, workspaceId: workspace, dateFilter: this.DATE_FILTER });
    }.bind(this));
  },

  showEsmModal: function(payload) {
    new SideModalActions({
      data: { template_data: payload },
      template: PARTIALS.esm_export_ticket,
      trigger: this.triggerElement
    });
    this.exportTicketModal = {
      hide: function() {
        jQuery('#side-modal-close').trigger('click');
      }
    };
    var self = this;
    // init events after opening SideModal
    setTimeout(function() {
      self.initDateRangeFilter();
      self.initEsmFieldsSelectionEvents();
    })
  },

  initDateRangeFilter: function() {
    // predfined ranges dropdown
    var dateField = document.getElementById('date_filter');
    new PowerSelect({
      el: dateField
    });

    var startDate = document.getElementById('start_date');
    var endDate = document.getElementById('end_date');
    var startDateContainer = startDate.parentElement;
    var endDateContainer = endDate.parentElement;

    dateField.addEventListener('change', function (ev) {
      var dateRangePickerOption = '4';
      var display = ev.target.value === dateRangePickerOption ? 'block' : 'none';
      startDateContainer.style.display = display;
      endDateContainer.style.display = display;
    });

    startDateContainer.style.display = 'none';
    endDateContainer.style.display = 'none';

    this.setDateRangePickerConfig(startDate, endDate);

    new DatePicker(startDateContainer);
    new DatePicker(endDateContainer);
    this.initDateRangePickerEvents();
  },

  initEsmFieldsSelectionEvents: function() {
    var form = jQuery('.esm-export-ticket-form');
    var fieldsTemplate = HBSUtils.getTemplate('support_v2/partials/export_ticket_fields');
    var submitBtn = jQuery('#ticket-export-submit');
    var self = this;

    form.off('.exportTickets');
    form.on('change.exportTickets', '.workspace-toggle', function() {
      var fieldsContainer = jQuery(this).closest('.ws-fields-container');
      if (this.checked) {
        var workspaceId = fieldsContainer.data('workspace');
        var selectWorkspace = function() {
          fieldsContainer.append(fieldsTemplate({
            fields: self.workspaceFields[workspaceId],
            workspaceId: workspaceId
          }));
          fieldsContainer.addClass('selected');
        };
        if (self.workspaceFields[workspaceId]) {
          selectWorkspace();
        } else {
          submitBtn.attr('disabled', true);
          performServerCall({
            url: API_URLS.ticket.configureExport + '?workspace_id=' + workspaceId,
            type: 'GET'
          }).then(function (fields) {
            self.workspaceFields[workspaceId] = fields;
            selectWorkspace();
            submitBtn.attr('disabled', false);
          });
        }
      } else {
        fieldsContainer.removeClass('selected').find('.ws-fields').remove();
        fieldsContainer.find('.toggle-select-all .checkbox').prop('checked', false);
      }
    });
    form.on('change.exportTickets', '.toggle-select-all.single-ws .checkbox', function() {
      jQuery(this).closest('.export-fields').find('.ws-fields input:not([disabled])').prop('checked', this.checked);
    });
    form.on('change.exportTickets', '.toggle-select-all:not(.single-ws) .checkbox', function() {
      jQuery(this).closest('.ws-fields-container').find('.ws-fields input:not([disabled])').prop('checked', this.checked);
    });
    form.on('change.exportTickets', '.nested-parent', function() {
      jQuery(this).closest('li').find('.nested-fields-container input.nested-child:not([disabled])').prop('checked', this.checked);
    });
    form.on('click.exportTickets', '#ticket-export-cancel', function() {
      jQuery('#side-modal-close').trigger('click');
    });
    form.on('click.exportTickets', '#ticket-export-submit', function(event) {
      event.preventDefault();
      if (form.valid()) self.submitForm();
    });
  },

  setDateRangePickerConfig: function(startDate, endDate) {
    var maxDate = new Date();
    maxDate.setHours(23, 59, 59); // set max hours of today (max hours - 1, max mins - 1, max secs - 1)

    var minDate = new Date();
    var startDateValue = new Date();
    var month = minDate.getMonth() - 6; // set last 6 months range
    if (month < 0) { // add previous year if current year month is < 6 months range
      minDate.setFullYear(minDate.getFullYear() - 1);
      month = 12 + month;
    }
    minDate.setMonth(month);
    month = startDateValue.getMonth() - 1;
    if (month < 0) {
      startDateValue.setFullYear(startDateValue.getFullYear() - 1);
      month = 12 + month;
    }
    startDateValue.setMonth(month);
    startDate.setAttribute('data-min', minDate.toDateString());
    startDate.setAttribute('data-max', maxDate.toUTCString());
    endDate.setAttribute('data-min', startDateValue.toDateString());
    endDate.setAttribute('data-max', maxDate.toUTCString());
    startDate.value = Date.parse(startDateValue).toString(getDateFormat('datetime_placeholder').toLowerCase().replace(/m/g, 'M'));
    startDate.setAttribute('data-prev-value', startDate.value);
    endDate.value = Date.parse(maxDate).toString(getDateFormat('datetime_placeholder').toLowerCase().replace(/m/g, 'M'));
    endDate.setAttribute('data-prev-value', endDate.value);
  },

  initDateRangePickerEvents: function() {
		var startDate = document.getElementById('start_date');
		var endDate = document.getElementById('end_date');
    startDate.addEventListener('change', function (ev) {
      if (this.dateValidate(startDate, ev.target.value)) {
        endDate.setAttribute('data-min',
          Date.parseExact(ev.target.value, DateUtils.DATE_PARSE_STRING).toUTCString());
      }
    }.bind(this));
    endDate.addEventListener('change', function (ev) {
      if (this.dateValidate(endDate, ev.target.value)) {
        var currentDateArr = new Date().toUTCString().split(' ');
        var setDate = Date.parseExact(ev.target.value, DateUtils.DATE_PARSE_STRING);
        var parsedDate = setDate.toDateString();
        var length = currentDateArr.length;
        parsedDate += ' ' + currentDateArr[length - 2] + ' ' + currentDateArr[length - 1];
        startDate.setAttribute('data-max', parsedDate);
      }
    }.bind(this));
  },

  dateValidate: function(el, value) {
    var setDate = Date.parseExact(value, DateUtils.DATE_PARSE_STRING);
    var isValid = false;
    if (setDate) {
      var minDate = new Date(el.getAttribute('data-min'));
      minDate.setHours(0, 0, 0, 0);
      var maxDate = new Date(el.getAttribute('data-max'));
      maxDate.setHours(0, 0, 0, 0);
      setDate.setHours(0, 0, 0, 0);
      if (setDate < minDate || setDate > maxDate) {
        isValid = false;
      }
      else {
        isValid = true;
      }
    }
    if (!isValid) {
      el.value = el.getAttribute('data-prev-value');
    }
    else {
      el.setAttribute('data-prev-value', value);
    }
    return isValid;
  },

  convertToFilterFormat: function(el) {
    var dateParts = el.value.split('-');
    var abbreviatedMonthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    if(getDateFormat('datetime_placeholder') === 'MM-DD-YYYY') {
      // Sample Date Format: Nov 14, 2023
      el.value = abbreviatedMonthNames[parseInt(dateParts[0]) - 1] + ' ' + dateParts[1] + ', ' + dateParts[2];
    } else {
      // Sample Date Format: 14 Nov, 2023 , 2023 Nov, 14
      el.value = dateParts[0] + ' ' + abbreviatedMonthNames[parseInt(dateParts[1]) - 1] + ', ' + dateParts[2];
    } 
  },

  submitForm: function() {
    var form = document.forms["export-ticket-form"];
    var filterName = this.ticketParams.wf_filter;
    var requestedBy = this.ticketParams.requested_by;
    this.convertToFilterFormat(form.start_date);
    this.convertToFilterFormat(form.end_date);
    var formData = this.getFormData(form);
    var self = this;
    performServerCall({
      url: API_URLS.ticket.exportTicket + filterName + '&requested_by=' + requestedBy,
      type: 'POST',
      contentType: false,
      processData: false,
      data: formData
    }).then(function (res) {
      self.exportTicketModal.hide();
      new FSToastr({
        message: res.flash_msg,
        type: 'success'
      }, true, true);
    }).catch(function () {
      self.exportTicketModal.hide();
      new FSToastr({
        message: I18n.t('portal.common.something_went_wrong'),
        type: 'error'
      }, true, true);
    });
  },

  getFormData: function (form) {
    var currentFormData = new FormData(form);

    if (!PORTAL.workspace_data.export_ticket_workspace_fields) {
      var workspaces = this.ticketsWorkspaces.filter(function (workspaceId) {
        return workspaceId !== WORKSPACE_IDS.primary_workspace;
      });

      var workspaceFieldsValue = [];
      this.workspaceFields[WORKSPACE_IDS.primary_workspace].forEach(function (obj) {
        workspaceFieldsValue.push(obj['value']);
      });

      var selectedFormFields = [];

      var currentFormEntriesIterator = currentFormData.entries();
      for (var entry = currentFormEntriesIterator.next(); !entry.done; entry = currentFormEntriesIterator.next()) {
        var foundedKey = workspaceFieldsValue.find(function (field) {
          return entry.value[0].indexOf(field) > -1;
        });
        if (foundedKey) {
          selectedFormFields.push({key: foundedKey, value: entry.value[1]});
        }
      }
      workspaces.forEach(function (workspace) {
        currentFormData.append("[workspace_ids][]", workspace);
        selectedFormFields.forEach(function (fieldObj) {
          currentFormData.append("export_fields[" + workspace + "][" + fieldObj.key + "]", fieldObj.value);
        });
      });
      currentFormData.append("merge_workspace", "true");
    }

    return currentFormData;
  }
}

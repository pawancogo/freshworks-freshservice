!(function ($) {
  $(document).on("exportCalendarTemplateEvent", function () {
    loadExportCalendarTemplate();
  });

  $(document).on("submit.export-by-type-container", "#ical-form", function () {
    if (!$("#ical")[0].checked) {
      return false;
    }
    callExportCalendar("ical", function() {
      ItilUtil.showToastr(
        I18n.t("js_translations.calendar.oncall.export_success"),
        "success"
      );
    });
    return false;
  });

  $(document).on("click.oncall_calendar", "#btn-webcal-export", function () {
    if (!$("#webcal")[0].checked) {
      return false;
    }
    callExportCalendar("webcal", function(response) {
      $("#btn-webcal-export").addClass("hide");
      $("#copy-webcal-link").removeClass("hide");
      $(".webcal-note").removeClass("invisible");
      $("#copy-webcal-link").attr("data-clipboard-text", response.webcal_url);
    });
  });

  $(document).on("click.oncall_calendar", "#copy-webcal-link", function () {
    ItilUtil.copyToClipboard("#copy-webcal-link");
  });

  /**----------------------------------------------
   * Function definitions
   *----------------------------------------------*/

  /**
   * Load export template
   */
  function loadExportCalendarTemplate() {
    var exportTypesArray = [
      {
        id: "webcal",
        name: I18n.t("js_translations.calendar.oncall.export_by_type.name", {
          name: ".webcal",
        }),
        checked: true,
        description: I18n.t(
          "js_translations.calendar.oncall.export_by_type.webcal.description"
        ),
      },
      {
        id: "ical",
        name: I18n.t("js_translations.calendar.oncall.export_by_type.name", {
          name: ".ical",
        }),
        checked: false,
        description: I18n.t(
          "js_translations.calendar.oncall.export_by_type.ical.description"
        ),
      },
    ];
    $("#sideModal-wrapper .sideModal").html(
      HBSUtils.getTemplate("oncall-calendar/export-calendar-by-type")({
        header: I18n.t(
          "js_translations.calendar.oncall.export_by_type.export_calendar"
        ),
        description: I18n.t(
          "js_translations.calendar.oncall.export_by_type.description"
        ),
        exportTypes: exportTypesArray,
        helpLink:
          "https://support.freshservice.com/en/support/solutions/articles/50000010035-using-the-on-call-calendar",
        cancel: I18n.t("js_translations.close"),
      })
    );
    setExportCalendarDatePickerRange();
  }

  /**
   * Set the datepickers configurations and validations
   */
  function setExportCalendarDatePickerRange() {
    var today = new Date();
    today.setHours(0, 0, 0, 0);

    var minDate = new Date(today);
    minDate.setDate(minDate.getDate() - 30);

    var maxDate = new Date(today);
    maxDate.setDate(maxDate.getDate() + 90);

    setDatePicker(
      "export-calendar-start-date",
      minDate,
      maxDate,
      "export-calendar-end-date"
    );
    setDatePicker(
      "export-calendar-end-date",
      minDate,
      maxDate,
      "export-calendar-start-date"
    );

    $.validator.addMethod(
      "validateStartDate",
      function (value, element) {
        var startDate = getDatepickerParseDate(value);
        if (!startDate) return false;
        return (
          this.optional(element) ||
          (startDate >= minDate && startDate <= maxDate)
        );
      },
      I18n.t(
        "js_translations.calendar.oncall.export_by_type.ical.validation.from_date"
      )
    );

    $.validator.addMethod(
      "validateEndDate",
      function (value, element) {
        var endDate = getDatepickerParseDate(value);
        if (!endDate) return false;
        var startDateText = $("#export-calendar-start-date").val();
        var startDate = $.datepicker.parseDate(
          getDateFormat("datepicker"),
          startDateText
        );

        return (
          this.optional(element) ||
          (endDate >= startDate && endDate >= minDate && endDate <= maxDate)
        );
      },
      I18n.t(
        "js_translations.calendar.oncall.export_by_type.ical.validation.to_date"
      )
    );

    $("#ical-form").validate({
      rules: {
        exportStartDate: {
          required: true,
          validateStartDate: true,
        },
        exportEndDate: {
          required: true,
          validateEndDate: true,
        },
      },
      errorPlacement: function (error, element) {
        error.insertAfter(element.next());
      },
    });
  }

  /**
   * Set the configurations for the datepickers
   * @param {*} datePickerId
   * @param {*} startDate
   * @param {*} endDate
   */
  function setDatePicker(
    datePickerId,
    startDate,
    endDate,
    secondaryDatePickerId
  ) {
    var configObj = {
      changeMonth: true,
      changeYear: true,
      numberOfMonths: 1,
      showButtonPanel: true,
      showOn: "both",
      dateFormat: getDateFormat("datepicker"),
      disabled: false,
      minDate: startDate,
      maxDate: endDate,
      onClose: function (selectedDate) {
        if ($("#" + secondaryDatePickerId).val()) {
          $("#btn-ical-export").removeClass("disabled");
        }
        // When a date is selected in the start datepicker, set it as minDate in the end datepicker
        if ("#" + datePickerId == "#export-calendar-start-date") {
          $("#export-calendar-end-date").datepicker(
            "option",
            "minDate",
            new Date(selectedDate)
          );
        }
        $("#" + datePickerId).valid();
        $("#" + secondaryDatePickerId).valid();
      },
    };

    $("#" + datePickerId)
      .datepicker(configObj)
      .attr("placeholder", getDateFormat("filter_format"));
  }

  /**
   * Parse datepicker value to date object
   * @param {*} date
   * @returns {date}
   */
  function getDatepickerParseDate(date) {
    var dateMomObj = moment(date);
    if (dateMomObj.isValid()) {
      return $.datepicker.parseDate(getDateFormat("datepicker"), date);
    }
    return null;
  }

  /**
   * Returns payload required for the export types
   * @param {*} exportType
   * @returns {object}
   */
  function constructExportPayload(exportType) {
    var payload = {};
    var scheduleId;
    var oncallInfo = $("#oncall_schedule_shift_val");
    if ($("#userSelectOptionOncall").hasClass("hide")) {
      var selectedGroup = $("#groupSelectOptionOncall").select2("data");
      scheduleId = selectedGroup.ocs_schedule_id;
    } else {
      scheduleId = oncallInfo.data("schedule-id");
    }
    var shiftId = oncallInfo.data("shift-id");
    var isUserSelected = $("#user-icon").hasClass("fc-state-active");
    if (shiftId && shiftId !== "all") {
      payload.shift_id = Number(shiftId);
    }
    if (scheduleId && scheduleId !== "all") {
      payload.schedule_id = Number(scheduleId);
    }

    if (isUserSelected) {
      var agentData = $("#userSelectOptionOncall").select2("data");
      var agentId = agentData && agentData.id;
      payload.user_id = agentId;
    }

    var rosterType = $("#rosterSelectOptionOncall").select2("data").id;
    if (rosterType != "ALL") {
      payload.roster_type = rosterType;
    }

    payload.export_type = exportType;

    if (exportType == "ical") {
      payload.start_time = moment($("#export-calendar-start-date").val()).toISOString();
      payload.end_time = moment($("#export-calendar-end-date").val()).toISOString();
    }
    return payload;
  }

  /**
   * Api call for export calendar
   * @param {*} type 
   */
  function callExportCalendar(type, onSuccess) {
    toggleBtnLoaderWithDisabled("btn-" + type + "-export", true);
    var payload = constructExportPayload(type);
    privateApiAjax({
      url: API_V2_PATH + "/oncall/shift-events/export",
      type: "GET",
      data: payload,
      success: function (response) {
        toggleBtnLoaderWithDisabled("btn-" + type + "-export", false);
        onSuccess(response);
      },
      error: function () {
        toggleBtnLoaderWithDisabled("btn-" + type + "-export", false);
        ItilUtil.showToastr(
          I18n.t("js_translations.common.something_went_wrong"),
          "error"
        );
      },
    });
  }

  /**
   * Show/hide loader icon for the targeted button
   * If hideText is true, then button text will be hidden
   * @param {*} btnId
   * @param {*} showLoading
   * @param {*} hideText
   */
  function toggleBtnLoaderWithDisabled(btnId, showLoading = false) {
    if (showLoading) {
      $("#" + btnId).addClass("disabled");
      $("#" + btnId + " .btn-text-display").addClass("hide");
      $("#" + btnId + " .loader").removeClass("hide");
    } else {
      $("#" + btnId).removeClass("disabled");
      $("#" + btnId + " .btn-text-display").removeClass("hide");
      $("#" + btnId + " .loader").addClass("hide");
    }
  }
})(window.jQuery);

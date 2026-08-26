/*
  * DatePicker with Accessibility
  * Improvised version of w3c's APG Example https://www.w3.org/TR/wai-aria-practices-1.2/examples/dialog-modal/datepicker-dialog.html
*/

/** Days per week: column count, modulo base for weekday math, and step for prev/next week. */
var DEFAULT_WEEK_DAYS = 7;

var DatePicker = function (container) {

  if(!(this instanceof DatePicker))
    return new DatePicker(container);

  this.dayLabels = I18n.t('js_translations.days');
  this.monthLabels = I18n.t('js_translations.months');
  this.dayLabelsShort = I18n.t('js_translations.datepicker.abbr_days');
  this.monthLabelsShort = I18n.t('js_translations.datepicker.abbr_months');

  this.container   = container;
  this.messageCursorKeys = I18n.t('js_translations.datepicker.nav_message');
  this.lastMessage = '';

  this.init();
};


DatePicker.prototype = {

  init: function () {
    /* Same week start as DateJS culture (public/javascripts/lang/dateJS/), loaded via cdn/support_v2_lang. */
    this.firstDayOfWeekJs = 0;
    if (Date.CultureInfo) {
      var fd = Date.CultureInfo.firstDayOfWeek;
      this.firstDayOfWeekJs = ((fd % DEFAULT_WEEK_DAYS) + DEFAULT_WEEK_DAYS) % DEFAULT_WEEK_DAYS;
    }

    this.reConstructInput();
    this.constructDialog();
    this.constructClearBtn();
    this.container.querySelectorAll('.timepicker').forEach(TimePicker);

    this.messageNode = this.dialogNode.querySelector('.message');

    this.dateInput = new CalendarButtonInput(this.inputNode, this.buttonNode, this);

    this.MonthYearNode = this.dialogNode.querySelector('.monthYear');

    this.prevMonthNode = this.dialogNode.querySelector('.prevMonth');
    this.nextMonthNode = this.dialogNode.querySelector('.nextMonth');
    this.monthSelector = this.dialogNode.querySelector('.monthSelector');
    this.yearSelector = this.dialogNode.querySelector('.yearSelector');

    this.tbodyNode = this.dialogNode.querySelector('table.dates tbody');
    this.lastRowNode = null;
    
    this.days = [];

    this.focusDay = new Date();
    this.selectedDay = new Date(0,0,1);

    this.isMouseDownOnBackground = false;

    if(typeof($.fn.powerselect)) {
      $(this.monthSelector).powerselect({
        className: 'month-power-select'
      });
      $(this.yearSelector).powerselect({
        className: 'year-power-select'
      });
    } 
    else if(typeof($.fn.select2)) {
      $(this.monthSelector).select2();
      $(this.yearSelector).select2();
    }

    this.keyCode = Object.freeze({
      'TAB': 9,
      'ENTER': 13,
      'ESC': 27,
      'SPACE': 32,
      'PAGEUP': 33,
      'PAGEDOWN': 34,
      'END': 35,
      'HOME': 36,
      'LEFT': 37,
      'UP': 38,
      'RIGHT': 39,
      'DOWN': 40
    });
    
    this.dateInput.init();
    this.attachEvents();
    this.constructGrid();
    this.updateGrid();
    this.setFocusDay();
  },

  reConstructInput: function() {
    var currentInputNode = this.container.querySelector('input.date.hasDatePicker');
    var currentInputValue = currentInputNode.value;

    this.datePickerContainer = document.createElement('div');
    this.datePickerContainer.className = 'datepicker-container';
    this.datePickerContainer.innerHTML = currentInputNode.outerHTML;

    this.container.insertBefore(this.datePickerContainer, currentInputNode.nextSibling);
    this.container.removeChild(currentInputNode);

    this.inputNode  = this.datePickerContainer.querySelector('input.date.hasDatePicker');
    this.inputNode.value = currentInputValue;
  },

  constructDialog: function() {

    this.buttonNode = document.createElement('div');
    this.buttonNode.className = "dialog-trigger ficon-calendar";
    this.buttonNode.setAttribute('role', 'button');
    this.buttonNode.setAttribute('tabindex', '0');
    this.buttonNode.setAria('haspopup', 'dialog');
    this.buttonNode.setAria('expanded', false);
    this.buttonNode.setAria('label', I18n.t('js_translations.datepicker.choose_date'));
    
    this.datePickerContainer.insertBefore(this.buttonNode, this.inputNode.nextSibling);

    this.dialogNode = document.createElement('div');
    this.dialogNode.className = "date-picker-dialog"
    this.dialogNode.setAttribute('role', 'dialog');
    this.dialogNode.setAria('modal', true);
    // this.dialogNode.setAria('la')

    var header = document.createElement('div');
    header.className = 'header';

    var monthSelectorContainer = this.constructMonthDropdown();
    var yearSelectorContainer = this.constructYearDropdown();

    var monthYear = document.createElement('h2');
    monthYear.className = "monthYear";
    monthYear.setAria('live', 'polite');

    var btnContainer = document.createElement('div');
    btnContainer.className = "btn-container";

    var btnPrevMonth = document.createElement('button');
    btnPrevMonth.className = "prevMonth ficon-arrow-left";
    btnPrevMonth.setAria('label', I18n.t('js_translations.datepicker.previous_month'));
    btnPrevMonth.innerHTML = "";

    var btnNextMonth = document.createElement('button');
    btnNextMonth.className = "nextMonth ficon-arrow-right";
    btnNextMonth.setAria('label', I18n.t('js_translations.datepicker.next_month'));
    btnNextMonth.innerHTML = "";

    btnContainer.appendChild(btnPrevMonth);
    btnContainer.appendChild(btnNextMonth);

    header.appendChild(monthSelectorContainer);
    header.appendChild(yearSelectorContainer);
    header.appendChild(btnContainer);

    this.dialogNode.appendChild(monthYear);
    this.dialogNode.appendChild(header);

    var table = document.createElement('table');
    table.className = 'dates';
    table.setAttribute('role', 'grid');

    var thead = document.createElement('thead');
    var tr = document.createElement('tr');
    var start = this.firstDayOfWeekJs % DEFAULT_WEEK_DAYS;
    for (var di = 0; di < DEFAULT_WEEK_DAYS; di++) {
      var idx = (start + di) % DEFAULT_WEEK_DAYS;
      var day = this.dayLabels[idx];
      var th = document.createElement('th');
      th.setAttribute('scope', 'col');
      th.setAttribute('abbr', day);
      th.setAria('label', day);
      th.innerHTML = this.dayLabelsShort[idx];
      tr.appendChild(th);
    }

    var tbody = document.createElement('tbody');

    thead.appendChild(tr);
    table.appendChild(thead);
    table.appendChild(tbody);
    
    this.dialogNode.appendChild(table);

    var messageNode = document.createElement('span');
    messageNode.className = 'message';

    this.dialogNode.appendChild(messageNode);

    this.datePickerContainer.insertBefore(this.dialogNode, this.buttonNode.nextSibling);
  },

  constructMonthDropdown: function() {
    var selectContainer = document.createElement('div');
    var select = document.createElement('select');
    select.className = 'monthSelector';
    
    select.setAria('label',  I18n.t('js_translations.datepicker.month'));
    this.monthLabels.forEach(function(month, i){
      var option = document.createElement('option');
      option.innerHTML = this.monthLabelsShort[i];
      option.value = i;
      option.setAria('label', month);
      select.appendChild(option);
    }.bind(this));

    selectContainer.appendChild(select);

    return selectContainer;
  },

  constructYearDropdown: function() {
    var selectContainer = document.createElement('div');
    var select = document.createElement('select');
    select.className = 'yearSelector';
    
    select.setAria('label',  I18n.t('js_translations.datepicker.year'));

    var yearFrom = 1901;
    // Upper bound matches agent/legacy jQuery UI datepickers (yearRange "1900:+10").
    var yearEnd = new Date().getFullYear() + 10;

    while(yearFrom <= yearEnd) {
      var option = document.createElement('option');
      option.innerHTML = yearFrom;
      option.value = yearFrom;
      select.appendChild(option);
      yearFrom++;
    }
    
    selectContainer.appendChild(select);

    return selectContainer;
  },

  constructGrid: function() {
    this.tbodyNode.innerHTML = '';
    var index = 0;
    for (var i = 0; i < 6; i++) {
      var row = this.tbodyNode.insertRow(i);
      this.lastRowNode = row;
      row.classList.add('dateRow');
      for (var j = 0; j < 7; j++) {
        var cell = document.createElement('td');
        cell.classList.add('dateCell');
        var cellButton = document.createElement('button');
        cellButton.classList.add('dateButton');
        cellButton.setAttribute('type', 'button');
        cell.appendChild(cellButton);
        row.appendChild(cell);
        var dpDay = new DatePickerDay(cellButton, this, index, i, j);
        dpDay.init();
        this.days.push(dpDay);
        index++;
      }
    }
  },

  constructClearBtn: function() {
    this.btnClear = document.createElement('button');
    this.btnClear.innerText = I18n.t('js_translations.datepicker.clear');
    this.btnClear.className = 'link btn-clear';

    this.container.appendChild(this.btnClear);

    if(this.inputNode.disabled) {
      this.btnClear.style.display = 'none';
    }
  },

  /* Sets the dropdown options position top or bottom 
     based on the location of the el in the dom */
  setDialogPosition: function() {
    this.dialogNode.classList.toggle('top', (window.innerHeight - this.buttonNode.getBoundingClientRect().top) < 300);
  },

  attachEvents: function() {
    this.prevMonthNode.addEventListener('click', this.handlePreviousMonthButton.bind(this));
    this.nextMonthNode.addEventListener('click', this.handleNextMonthButton.bind(this));

    this.prevMonthNode.addEventListener('keydown', this.handlePreviousMonthButton.bind(this));
    this.nextMonthNode.addEventListener('keydown', this.handleNextMonthButton.bind(this));

    this.monthSelector.addEventListener('change', this.handleMonthChange.bind(this));
    this.yearSelector.addEventListener('change', this.handleYearChange.bind(this));

    var handleSelectorKeyEvents = this.handleSelectorKeyEvents.bind(this);
    this.dialogNode.querySelectorAll('.header > div').forEach(function(selectorContainer){
      selectorContainer.addEventListener('keydown', handleSelectorKeyEvents, true);
    });

    this.container.addEventListener('disable', this.disable.bind(this));
    this.container.addEventListener('enable', this.enable.bind(this));
    
    document.body.addEventListener('mousedown', this.handleBackgroundMouseDown.bind(this), true);
    document.body.addEventListener('mouseup', this.handleBackgroundMouseUp.bind(this), true);
  },

  isSameDay: function (day1, day2) {
    return (day1.getFullYear() == day2.getFullYear()) &&
          (day1.getMonth() == day2.getMonth()) &&
          (day1.getDate() == day2.getDate());
  },

  isNotSameMonth: function (day1, day2) {
    return (day1.getFullYear() != day2.getFullYear()) ||
          (day1.getMonth() != day2.getMonth());
  },

  getDataMinMax: function(boundary) {
    return this.inputNode.getAttribute('data-' + boundary) ? new Date(this.inputNode.getAttribute('data-' + boundary)) : null;
  },

  /** @param {number} jsWeekday - value from Date#getDay() (0 = Sunday … 6 = Saturday) */
  getDayOffset: function (jsWeekday) {
    return (jsWeekday - this.firstDayOfWeekJs + DEFAULT_WEEK_DAYS) % DEFAULT_WEEK_DAYS;
  },

  updateGrid: function () {

    var i, disableFlag;
    var fd = this.focusDay;

    this.MonthYearNode.innerHTML = this.monthLabels[fd.getMonth()] + ' ' + fd.getFullYear();
    this.monthSelector.value = fd.getMonth();
    this.yearSelector.value = fd.getFullYear();

    if(!this.disableSelectorTrigger) {
      $(this.monthSelector).trigger('change');
      $(this.yearSelector).trigger('change');
    }
    this.disableSelectorTrigger = false;

    var firstDayOfMonth = new Date(fd.getFullYear(), fd.getMonth(), 1);
    var dayOfWeek = firstDayOfMonth.getDay();
    var gridStartOffset = this.getDayOffset(dayOfWeek);

    firstDayOfMonth.setDate(firstDayOfMonth.getDate() - gridStartOffset);

    var d = new Date(firstDayOfMonth);

    var dateMin = this.getDataMinMax('min');
    var dateMax = this.getDataMinMax('max');

    if(dateMin && (this.focusDay < new Date(dateMin)))
      this.focusDay = new Date(dateMin);

    if(dateMax && (this.focusDay >= new Date(dateMax)))
      this.focusDay = new Date(dateMax);

    for (i = 0; i < this.days.length; i++) {
      disableFlag = d.getMonth() != fd.getMonth() 
      if(!disableFlag) {
        disableFlag = (dateMin) ? d < dateMin : disableFlag;
        disableFlag = (!disableFlag && dateMax) ? d >= dateMax : disableFlag;
      }
      this.days[i].updateDay(disableFlag, d, this.isSameDay(d, this.selectedDay));
      d.setDate(d.getDate() + 1);
    }

    this.hightlightToday();
    this.hideInvalidRow();
  },

  hightlightToday: function() {
    var todayVal = this.getTodayValue();
    var selectedToday = this.tbodyNode.querySelector('.today');

    if(selectedToday && selectedToday.getAttribute('data-date') !== todayVal) {
      selectedToday.classList.remove('today');
    }
      
    var todayDom = this.tbodyNode.querySelector('[data-date="' + todayVal + '"]');
    todayDom ? todayDom.classList.add('today') : null;
  },

  hideInvalidRow: function() {
    var firstTr = this.tbodyNode.querySelector('tr');
    var lastTr = this.tbodyNode.querySelector('tr.dateRow:last-child');

    firstTr.style.display = 'table-row';
    lastTr.style.display = 'table-row';

    if (!firstTr.querySelectorAll('button:not([disabled])').length)
      firstTr.style.display = 'none';

    if (!lastTr.querySelectorAll('button:not([disabled])').length)
      lastTr.style.display = 'none';
  },

  setFocusDay: function (flag) {

    if (typeof flag !== 'boolean') {
      flag = true;
    }

    var fd = this.focusDay;

    function checkDay (d) {

      d.domNode.setAttribute('tabindex', '-1');
      if (this.isSameDay(d.day, fd)) {
        d.domNode.setAttribute('tabindex', '0');
        if (flag) {
          d.domNode.focus();
        }
      }
    }


    this.days.forEach(checkDay.bind(this));
  },

  show: function () {
    if(this.inputNode.disabled) return;

    this.dialogNode.style.display = 'block';
    this.setDialogPosition();
    this.buttonNode.toggleAria('expanded');

    this.getDateInput();
    this.updateGrid();
    this.setFocusDay();

  },

  isOpen: function () {
    return window.getComputedStyle(this.dialogNode).display !== 'none';
  },

  hide: function () {

    this.setMessage('');

    this.dialogNode.style.display = 'none';
    this.buttonNode.toggleAria('expanded');

    this.hasFocusFlag = false;
    this.dateInput.setFocus();
  },

  handleBackgroundMouseDown: function (event) {
    if (!this.buttonNode.contains(event.target) &&
        !this.dialogNode.contains(event.target)) {

      this.isMouseDownOnBackground = true;

      if (this.isOpen()) {
        this.hide();
        // event.stopPropagation();
        // event.preventDefault();
      }
    }
  },

  handleBackgroundMouseUp: function () {
    this.isMouseDownOnBackground = false;
  },

  setFocusDayMonthYear: function(dateValue) {
    dateValue = dateValue || {};
    var month = dateValue.month || this.monthSelector.value;
    var year = dateValue.year || this.yearSelector.value;
    // Manually setting the FocusDay month & year, as the month and year are being overridden because of the dateMin/dateMax values.
    if (this.focusDay.getDate() > 28) {
      // Prevent month rollover by setting date to 1 if current date may not exist in target month
      this.focusDay.setDate(1);
    }
    this.focusDay.setMonth(month);
    this.focusDay.setFullYear(year);
  },

  handleNextMonthButton: function (event) {
    this.setFocusDayMonthYear();
    var flag = false;

    switch (event.type) {

      case 'keydown':

        switch (event.keyCode) {
          case this.keyCode.ESC:
            this.hide();
            flag = true;
            break;

          case this.keyCode.ENTER:
            event.preventDefault();
            this.moveToNextMonth();
            this.setFocusDay(false);
            flag = true;
            break;
        }

        break;

      case 'click':
        event.preventDefault();
        this.moveToNextMonth();
        this.setFocusDay(false);
        break;

      default:
        break;
    }

    if (flag) {
      event.stopPropagation();
      event.preventDefault();
    }
  },

  handlePreviousMonthButton: function (event) {
    this.setFocusDayMonthYear();
    var flag = false;
    
    switch (event.type) {

      case 'keydown':

        switch (event.keyCode) {
          case this.keyCode.ESC:
            this.hide();
            flag = true;
            break;

          case this.keyCode.ENTER:
            event.preventDefault();
            this.moveToPreviousMonth();
            this.setFocusDay(false);
            flag = true;
            break;
        }

        break;

      case 'click':
        event.preventDefault();
        this.moveToPreviousMonth();
        this.setFocusDay(false);
        flag = true;
        break;

      default:
        break;
    }

    if (flag) {
      event.stopPropagation();
      event.preventDefault();
    }
  },

  handleMonthChange: function(event) {
    this.disableSelectorTrigger = true;
    this.setFocusDayMonthYear({ month: event.currentTarget.value })
    this.updateGrid();
    this.setFocusDay(false);
  },

  handleYearChange: function(event) {
    this.disableSelectorTrigger = true;
    this.setFocusDayMonthYear({ year: event.currentTarget.value })
    this.updateGrid();
    this.setFocusDay(false);
  },

  handleSelectorKeyEvents: function(event) {
    if(!this.dialogNode.querySelectorAll('.power-select-container.active').length){
      switch (event.keyCode) {
        case this.keyCode.ESC:
          this.hide();
          event.stopPropagation();
          break;
        
        case this.keyCode.TAB:
          if(event.shiftKey && event.target.id === 'power-select-trigger-' + this.monthSelector.getAttribute('data-power-select-id')) {
            event.preventDefault();
            this.setFocusDay();
          }
          break;

        default:
          break;
      }
    }
      
  },
 
  moveToNextYear: function () {
    this.checkDateAndUpdateFocusDay(this.focusDay.getFullYear() + 1, this.focusDay.getMonth());
    this.updateGrid();
  },

  moveToPreviousYear: function () {
    this.checkDateAndUpdateFocusDay(this.focusDay.getFullYear() - 1, this.focusDay.getMonth());
    this.updateGrid();
  },

  moveToNextMonth: function () {
    this.checkDateAndUpdateFocusDay(this.focusDay.getFullYear(), this.focusDay.getMonth() + 1);
    this.updateGrid();
  },

  moveToPreviousMonth: function () {
    this.checkDateAndUpdateFocusDay(this.focusDay.getFullYear(), this.focusDay.getMonth() - 1);
    this.updateGrid();
  },

  moveFocusToDay: function (day) {
    var d = this.focusDay;

    this.focusDay = day;

    if ((d.getMonth() != this.focusDay.getMonth()) ||
        (d.getYear() != this.focusDay.getYear())) {
      this.updateGrid();
    }
    this.setFocusDay();
  },

  moveFocusToNextDay: function () {
    var d = new Date(this.focusDay);
    d.setDate(d.getDate() + 1);
    this.moveFocusToDay(d);
  },

  moveFocusToNextWeek: function () {
    var d = new Date(this.focusDay);
    d.setDate(d.getDate() + 7);
    this.moveFocusToDay(d);
  },

  moveFocusToPreviousDay: function () {
    var d = new Date(this.focusDay);
    d.setDate(d.getDate() - 1);
    this.moveFocusToDay(d);
  },

  moveFocusToPreviousWeek: function () {
    var d = new Date(this.focusDay);
    d.setDate(d.getDate() - 7);
    this.moveFocusToDay(d);
  },

  moveFocusToFirstDayOfWeek: function () {
    var d = new Date(this.focusDay);
    var offset = this.getDayOffset(d.getDay());
    d.setDate(d.getDate() - offset);
    this.moveFocusToDay(d);
  },

  moveFocusToLastDayOfWeek: function () {
    var d = new Date(this.focusDay);
    var offset = this.getDayOffset(d.getDay());
    d.setDate(d.getDate() - offset + (DEFAULT_WEEK_DAYS - 1));
    this.moveFocusToDay(d);
  },

  setTextboxDate: function (day) {
    if (day) {
      this.dateInput.setDate(day);
    }
    else {
      this.dateInput.setDate(this.focusDay);
    }
  },

  getDateInput: function () {

    var parts = this.dateInput.getDate().split('-');

    var validatedDate = this.dateInput.validateDate(parts);

    if (validatedDate) {
      this.focusDay = validatedDate;
      this.selectedDay = new Date(this.focusDay);
    }
    else {
      // If not a valid date (MM/DD/YY) initialize with todays date
      this.focusDay = new Date();
      this.selectedDay = new Date(0,0,1);
    }

  },

  getDateForButtonLabel: function (year, month, day) {
    if (typeof year !== 'number' || typeof month !== 'number' || typeof day !== 'number') {
      this.selectedDay = this.focusDay;
    }
    else {
      this.selectedDay = new Date(year, month, day);
    }

    var label = this.dayLabels[this.selectedDay.getDay()];
    label += ' ' + this.monthLabels[this.selectedDay.getMonth()];
    label += ' ' + (this.selectedDay.getDate());
    label += ', ' + this.selectedDay.getFullYear();
    return label;
  },

  getTodayValue: function() {
    var today = new Date();
    var monthToday = today.getMonth()+1;
    var dateToday = today.getDate();

    if(monthToday < 10) 
      monthToday = '0' + monthToday;
    
    if(dateToday < 10)
      dateToday = '0' + dateToday;

    return today.getFullYear() + '-' + monthToday + '-' + dateToday;
  },

  setMessage: function (str) {

    function setMessageDelayed () {
      this.messageNode.textContent = str;
    }

    if (str !== this.lastMessage) {
      setTimeout(setMessageDelayed.bind(this), 200);
      this.lastMessage = str;
    }
  },

  disable: function() {
    this.isDisabled = true;

    this.container.classList.add('disabled');
    this.inputNode.disabled = true;
    this.buttonNode.removeAttribute('tabindex');

    this.container.querySelectorAll('input.timepicker').forEach(function(elem) {
      elem.disabled = true;
      elem.onchange();
    });
  },

  enable: function() {
    this.isDisabled = false;
    
    this.container.classList.remove('disabled');
    this.inputNode.disabled = false;
    this.buttonNode.setAttribute('tabindex', 0);

    this.container.querySelectorAll('input.timepicker').forEach(function(elem) {
      if(elem.disabled) {
        elem.disabled = false;
        elem.onchange();
      }
    });
  },
  /** 
   * @description - If currently focussed date is not present in the navigating Month/Year, the datepicker skips that month. This method will avoid this behaviour from happening.
   * @function checkDateAndUpdateFocusDay - Will check if currently focussed date is available in the navigating date, if not update the focusDay to first day of the navigating month. 
   * @param {*} year - Year to navigate
   * @param {*} month - Month to navigate
   * @example
   * Say, Currently focussed day is 30 Jan 2023
   * User navigating to Feb 2023, date 30 is not available in Feb, so this method set focus to 1st day of Feb
   * If this method is not used, the datepicker will skip the Feb month.
   */
  checkDateAndUpdateFocusDay: function(year, month){
    var lastAvailableDate = new Date(year, month+1, 0).getDate();
    if(this.focusDay.getDate() > lastAvailableDate){ //checking if date is available in the next month/year
      this.focusDay.setDate(1); //Updating focusDay's date to 1st 
    }
    this.focusDay.setFullYear(year);
    this.focusDay.setMonth(month);
  }
}

var DatePickerDay = function (domNode, datepicker, index, row, column) {

  this.index = index;
  this.row = row;
  this.column = column;

  this.day = new Date();

  this.domNode = domNode;
  this.datepicker = datepicker;

  this.keyCode = Object.freeze({
    'TAB': 9,
    'ENTER': 13,
    'ESC': 27,
    'SPACE': 32,
    'PAGEUP': 33,
    'PAGEDOWN': 34,
    'END': 35,
    'HOME': 36,
    'LEFT': 37,
    'UP': 38,
    'RIGHT': 39,
    'DOWN': 40
  });
};

DatePickerDay.prototype.init = function () {
  this.domNode.setAttribute('tabindex', '-1');
  this.domNode.addEventListener('mousedown', this.handleMouseDown.bind(this));
  this.domNode.addEventListener('keydown', this.handleKeyDown.bind(this));
  this.domNode.addEventListener('focus', this.handleFocus.bind(this));

  this.domNode.innerHTML = '-1';

};

DatePickerDay.prototype.isDisabled = function () {
  return this.domNode.classList.contains('disabled');
};

DatePickerDay.prototype.updateDay = function (disable, day, selected) {

  this.day = new Date(day);

  var d = this.day.getDate().toString();
  if (this.day.getDate() <= 9) {
    d = '0' + d;
  }

  var m = this.day.getMonth() + 1;
  if (this.day.getMonth() < 9) {
    m = '0' + m;
  }

  this.domNode.setAttribute('tabindex', '-1');
  this.domNode.removeAttribute('aria-selected');
  this.domNode.setAttribute('data-date', this.day.getFullYear() + '-' + m + '-' + d);
  this.domNode.setAria('label', this.day.toLocaleDateString(I18n.currentLocale, {
    weekday : 'long', 
    year    : 'numeric',
    month   : 'long',
    day     : 'numeric'
  }));

  if (disable) {
    this.domNode.classList.add('disabled');
    this.domNode.setAttribute('disabled', true);
    this.domNode.innerHTML = this.day.getDate();
  }
  else {
    this.domNode.classList.remove('disabled');
    this.domNode.removeAttribute('disabled');
    this.domNode.innerHTML = this.day.getDate();
    if (selected) {
      this.domNode.setAttribute('aria-selected', 'true');
      this.domNode.setAttribute('tabindex', '0');
    }
  }

};

DatePickerDay.prototype.handleKeyDown = function (event) {
  var flag = false;

  switch (event.keyCode) {

    case this.keyCode.ESC:
      this.datepicker.hide();
      flag = true;
      break;

    case this.keyCode.TAB:
      // this.datepicker.cancelButtonNode.focus();
      $(this.datepicker.monthSelector).powerselect().trigger.focus();
      if (event.shiftKey) {
        this.datepicker.nextMonthNode.focus();
      }
      this.datepicker.setMessage('');
      flag = true;
      break;

    case this.keyCode.ENTER:
    case this.keyCode.SPACE:
      this.datepicker.setTextboxDate(this.day);
      this.datepicker.hide();
      flag = true;
      break;

    case this.keyCode.RIGHT:
      this.datepicker.moveFocusToNextDay();
      flag = true;
      break;

    case this.keyCode.LEFT:
      this.datepicker.moveFocusToPreviousDay();
      flag = true;
      break;

    case this.keyCode.DOWN:
      this.datepicker.moveFocusToNextWeek();
      flag = true;
      break;

    case this.keyCode.UP:
      this.datepicker.moveFocusToPreviousWeek();
      flag = true;
      break;

    case this.keyCode.PAGEUP:
      if (event.shiftKey) {
        this.datepicker.moveToPreviousYear();
      }
      else {
        this.datepicker.moveToPreviousMonth();
      }
      this.datepicker.setFocusDay();
      flag = true;
      break;

    case this.keyCode.PAGEDOWN:
      if (event.shiftKey) {
        this.datepicker.moveToNextYear();
      }
      else {
        this.datepicker.moveToNextMonth();
      }
      this.datepicker.setFocusDay();
      flag = true;
      break;

    case this.keyCode.HOME:
      this.datepicker.moveFocusToFirstDayOfWeek();
      flag = true;
      break;

    case this.keyCode.END:
      this.datepicker.moveFocusToLastDayOfWeek();
      flag = true;
      break;
  }

  if (flag) {
    event.stopPropagation();
    event.preventDefault();
  }
};

DatePickerDay.prototype.handleMouseDown = function (event) {

  if (!this.isDisabled()) {
    this.datepicker.setTextboxDate(this.day);
    this.datepicker.hide();
  }

  event.stopPropagation();
  event.preventDefault();

};

DatePickerDay.prototype.handleFocus = function () {
  this.datepicker.setMessage(this.datepicker.messageCursorKeys);
};

var CalendarButtonInput = function (inputNode, buttonNode, datepicker) {
  this.inputNode    = inputNode;
  this.buttonNode   = buttonNode;
  this.imageNode    = false;
  this.dateFormat   = getDateFormat('datetime_placeholder');
  this.inputNode.placeholder = this.dateFormat;
  this.btnClear     = this.inputNode.parentElement.parentElement.querySelector('.btn-clear');

  this.datepicker = datepicker;

  this.defaultLabel =  I18n.t('js_translations.datepicker.choose_date');
  this.inputNode.setAttribute('data-date', '');
  this.inputNode.setAttribute('maxlength', '12');

  this.keyCode = Object.freeze({
    'ENTER': 13,
    'SPACE': 32
  });
};

CalendarButtonInput.prototype.init = function () {
  this.buttonNode.addEventListener('click', this.handleClick.bind(this));
  this.buttonNode.addEventListener('keydown', this.handleKeyDown.bind(this));
  this.buttonNode.addEventListener('focus', this.handleFocus.bind(this));

  this.inputNode.addEventListener('focus', this.updateFocus.bind(this));
  this.inputNode.addEventListener('blur', this.updateDateFromInput.bind(this));
  this.inputNode.addEventListener('keydown', this.handleKeyDown.bind(this));
  this.btnClear.addEventListener('click', this.clearDate.bind(this), true);

  if(this.inputNode.value) this.updateDateFromInput();
};

CalendarButtonInput.prototype.updateFocus = function() {
  this.datepicker.datePickerContainer.classList.add('focussed');
};

CalendarButtonInput.prototype.updateDateFromInput = function() {
  var value = this.inputNode.value;
  this.datepicker.datePickerContainer.classList.remove('focussed');
  if(value !== this.getDate()) {
    var parts = value.trim().split('-');
    var validatedDate = this.validateDate(parts);

    var regex = new RegExp(/([0-9]|[-])*\w/g);
    var validDate = validatedDate ? (value.trim().match(regex).length === 1) : validatedDate;
    
    if (validDate){
      this.inputNode.setAttribute('data-date',value);
      this.datepicker.focusDay = validatedDate;
      this.inputNode.setAria('invalid', false);
      this.btnClear.classList.add('date-available');
      jQuery(this.inputNode).trigger('change');
    } else {
      this.inputNode.setAttribute('data-date', null);
      this.inputNode.setAria('invalid', value.length > 0);
    }
    if(!value){
      this.btnClear.classList.remove('date-available');
    }

    // We should call the jquery validator only after setting the aria-ivalid attribute
    jQuery(this.inputNode).valid();
  }
  
};

CalendarButtonInput.prototype.handleKeyDown = function (event) {
  var flag = false;
  switch (event.keyCode) {

    case this.keyCode.SPACE:
    case this.keyCode.ENTER:
      this.datepicker.show();
      this.datepicker.setFocusDay();
      flag = true;
      break;

    default:
      break;
  }

  if (flag) {
    event.stopPropagation();
    event.preventDefault();
  }
};

CalendarButtonInput.prototype.handleClick = function () {
  if (!this.datepicker.isOpen()) {
    this.datepicker.show();
    this.datepicker.setFocusDay();
  }
  else {
    this.datepicker.hide();
  }

  event.stopPropagation();
  event.preventDefault();

};

CalendarButtonInput.prototype.setLabel = function (str) {
  if (typeof str === 'string' && str.length) {
    str = ', ' + str;
  }
  this.buttonNode.setAttribute('aria-label', this.defaultLabel + str);
};

CalendarButtonInput.prototype.setFocus = function () {
  this.buttonNode.focus();
};

CalendarButtonInput.prototype.setDate = function (day) {
  var month = day.toLocaleDateString('en-US', {month: '2-digit'});
  var dayDate = day.toLocaleDateString('en-US', {day: '2-digit'});
  var year = day.toLocaleDateString('en-US', {year: 'numeric'});

  // For IE Issue - IE Adds wierd unicode charachter for `toLocaleDateString`
  // Ref: https://www.csgpro.com/blog/2016/08/a-bad-date-with-internet-explorer-11-trouble-with-new-unicode-characters-in-javascript-date-strings/
  if(dayDate.length > 2) {
    dayDate = dayDate.replace(/[^ -~]/g,'');
    month = month.replace(/[^ -~]/g,'');
    year = year.replace(/[^ -~]/g,'');
  }
  var dateValue = this.dateFormat.toLowerCase(), event;
  dateValue = dateValue.replace('mm', month).replace('dd', dayDate).replace('yyyy', year);

  this.inputNode.value = dateValue;
  if(typeof(Event) === 'function') {
    event = new Event('change', { bubbles: true });
  }
  else{
    event = document.createEvent('Event');
    event.initEvent('change', true, true);
  }
  this.inputNode.dispatchEvent(event);
  this.inputNode.setAria('invalid', false);
  this.inputNode.setAttribute('data-date', dateValue);
  this.btnClear.classList.add('date-available');

  if(this.inputNode.getAttribute('aria-describedby'))
    jQuery(this.inputNode).valid();

  var timepickerInput = this.datepicker.container.querySelector('input.timepicker');
  if(timepickerInput && timepickerInput.getAttribute('aria-describedby'))
    jQuery(timepickerInput).valid();
};

CalendarButtonInput.prototype.getDate = function () {
  return this.inputNode.getAttribute('data-date');
};

CalendarButtonInput.prototype.getDateLabel = function () {
  var label = '';

  var parts = this.inputNode.getAttribute('data-date').split('-');

  var validatedDate = this.validateDate(parts);
  if(validatedDate)
    label = this.datepicker.getDateForButtonLabel(validatedDate.getFullYear(), validatedDate.getMonth(), validatedDate.getDate());

  return label;
};

CalendarButtonInput.prototype.validateDate = function(parts) {
  if ((parts.length === 3) &&
      Number.isInteger(parseInt(parts[0])) &&
      Number.isInteger(parseInt(parts[1])) &&
      Number.isInteger(parseInt(parts[2]))) {
        var arrFormat = this.dateFormat.toLowerCase().split('-');
        var year = parseInt(parts[arrFormat.indexOf('yyyy')]);
        var month = parseInt(parts[arrFormat.indexOf('mm')]) - 1;
        var day = parseInt(parts[arrFormat.indexOf('dd')]);

        var lastDay = new Date(year, month + 1, 0);

        if(month < 0 || month > 11 || day < 1 || day > lastDay.getDate()) 
          return false;
        
        var inputDate = new Date();
        inputDate.setMonth(month);
        inputDate.setDate(day);
        inputDate.setFullYear(year);

        var dateMin = this.datepicker.getDataMinMax('min');
        var dateMax = this.datepicker.getDataMinMax('max');

        if(dateMin != null && inputDate < dateMin)
          return false;

        if(dateMax != null && inputDate > dateMax)
          return false;

        return inputDate;
  } 
  else {
    return false;
  }
};

CalendarButtonInput.prototype.handleFocus = function () {
  var dateLabel = this.getDateLabel();

  if (dateLabel) {
    this.setLabel(I18n.t('js_translations.timepicker.selected_date', {dateLabel: dateLabel}));
  }
  else {
    this.setLabel('');
  }
};

CalendarButtonInput.prototype.clearDate = function(e) {
  e.preventDefault();
  this.inputNode.value = '';
  this.inputNode.setAttribute('data-date', '');
  this.btnClear.classList.remove('date-available');
  jQuery(this.inputNode).trigger('change');
  if(this.inputNode.getAttribute('aria-describedby'))
    jQuery(this.inputNode).valid();
}

/* 
  * TimePicker
  * Extensive version of accessible power_select.js
*/
var TimePicker = function(inputNode) {

  if(!(this instanceof TimePicker)) 
    return new TimePicker(inputNode);

  this.inputNode = inputNode;


  // Reference: https://stackoverflow.com/a/9851769/2818230
  // Firefox 1.0+
  this.isFirefox = (typeof InstallTrigger !== 'undefined');
  // Safari 3.0+ "[object HTMLElementConstructor]" 
  this.isSafari = (/constructor/i.test(window.HTMLElement) || (function (p) { return p.toString() === "[object SafariRemoteNotification]"; })(!window['safari'] || (typeof safari !== 'undefined' && safari.pushNotification)));
  // Internet Explorer 6-11
  this.isIE = (/*@cc_on!@*/false || !!document.documentMode);

  this.render();

};

TimePicker.prototype.setTime = function(dateObj, timeData){
  
  timeData = timeData || {hours: 0, minutes:0, seconds:0, milliseconds:0};

  (timeData.hours || timeData.hours===0) && (dateObj.setHours(timeData.hours));
  (timeData.minutes || timeData.minutes===0) && (dateObj.setMinutes(timeData.minutes));
  (timeData.seconds || timeData.seconds===0) && (dateObj.setSeconds(timeData.seconds));
  (timeData.milliseconds || timeData.milliseconds===0) && (dateObj.setMilliseconds(timeData.milliseconds));
}

TimePicker.prototype.render = function() {
  var timeInterval = parseInt(this.inputNode.getAttribute('data-step')) || 15;
  var dateObj = new Date();
  this.setTime(dateObj);

  var timeLimit = new Date();
  this.setTime(timeLimit, {hours: 23, minutes: 59, seconds:0, milliseconds:0});

  var currDateTime    = Date.now();
  var currTimeIndex   = this.inputNode.value || null;

  var inputValueDateObj;
  if(this.inputNode.value){
    inputValueDateObj = new Date(Date.parse(this.inputNode.value))
    this.setTime(inputValueDateObj, {seconds:0, milliseconds:0})
  }

  if(this.inputNode.getAttribute('data-min')) {
    var minTime = new Date(this.inputNode.getAttribute('data-min'));
    this.setTime(dateObj, {hours: minTime.getHours(), minutes:minTime.getMinutes()})
  }

  if(this.inputNode.getAttribute('data-max')) {
    var maxTime = new Date(this.inputNode.getAttribute('data-max'));
    this.setTime(timeLimit, {hours: maxTime.getHours(), minutes: maxTime.getMinutes()})
  }
  
  this.timeList = [];
  var timeVal;

  while(dateObj < timeLimit) {
    timeVal = this.getTimeVal(dateObj);
    this.timeList.push(timeVal);
    
    oldDateObj = new Date(dateObj);

    this.setTime(dateObj, {minutes: dateObj.getMinutes() + timeInterval});
    
    // Setting the initial Timevalue ~ the current time
    if(currTimeIndex === null && ((dateObj.getTime() - currDateTime) >= 0)){
      currTimeIndex = this.timeList.length;
    }
    
    //Creating custom time option to the given input time that is not available in the current timeList 
    if(inputValueDateObj && (inputValueDateObj > oldDateObj) && (inputValueDateObj < dateObj)){
      this.timeList.push(this.getTimeVal(inputValueDateObj))
    }
  }

  this.initialTimeVal = (this.timeList[currTimeIndex]) ? this.timeList[currTimeIndex] : this.timeList[0];
  this.constructDropdown();
};

TimePicker.prototype.getTimeVal = function(dateObject){
  var timeFormatLang = {
    '12h' : 'en-US',
    '24h' : 'en-GB'
  };
  var currTimeFormat = USER_INFO ? USER_INFO.time_format : PORTAL.time_format;
  var locale=timeFormatLang[currTimeFormat];
  var options = {
    hour: '2-digit',
    minute: '2-digit'
  }

  if(this.isFirefox){
    locale = undefined;
    options['hour12'] = (currTimeFormat === '12h')
  }
 
  var timeValue = dateObject.toLocaleTimeString(locale, options);
  // Calling replaceDotToColonForTimeString method to convert any dot seperated time to colon seperated to maintain standardization. Currently we were getting dot separated "." time when Firefox browser language is set to Danish
  timeValue = this.replaceDotToColonForTimeString(timeValue);
  return this.isIE ? timeValue.replace(/[^ -~]/g,'') : timeValue;
}

TimePicker.prototype.constructDropdown = function() {
  var select = document.createElement('select');

  var label = I18n.t("js_translations.timepicker.title");
  var labelledById = this.inputNode.getAttribute('aria-labelledby');
  if(labelledById && document.getElementById(labelledById))
    label = document.getElementById(labelledById).innerText + ', ' + label;

  select.setAria('label', label);
  select.className = 'timepicker-selector';
  
  select.insertAdjacentHTML('afterbegin', '<option value="" disabled>HH:MM</option>');
  this.timeList.forEach(function(time){
    var option = document.createElement('option');
    option.value = time.replace(' ','').toLowerCase();
    option.innerText = time;
    select.appendChild(option);
  });

  this.select = select;
  this.select.value = (this.inputNode.value) ? this.inputNode.value : this.initialTimeVal && this.initialTimeVal.replace(' ','').toLowerCase();
  this.inputNode.parentNode.insertBefore(this.select, this.inputNode.nextSibling);

  this.PowerSelect = new PowerSelect({
    el: this.select,
    placeholder: 'HH:MM',
    className: 'timepicker-select'
  });
  if(!this.inputNode.value) this.PowerSelect.searchTextbox.value = '';
  select.value = '';

  this.PowerSelect.container.querySelector('.ficon-chevron-down').className = 'ficon-priority';

  this.updatePickerHandler = this.updatePicker.bind(this);
  this.inputNode.onchange  = this.updatePickerHandler;
  this.inputNode.oninvalid = this.validation.bind(this);

  this.select.addEventListener('change', this.updateTimeValue.bind(this));
  this.select.addEventListener('FsSelectClose', this.verifySelectedValue.bind(this));

  this.btnClear = this.select.parentElement.querySelector('.btn-clear');
  this.btnClear.addEventListener('click', this.clearTime.bind(this), true);

  this.PowerSelect.enable(!this.inputNode.disabled);
};

TimePicker.prototype.clearTime = function(e) {
  e.preventDefault();

  this.inputNode.onchange = null;
  this.select.value = this.initialTimeVal && this.initialTimeVal.replace(' ','').toLowerCase();
  this.inputNode.value = '';
  jQuery(this.select).trigger('change');
  this.inputNode.onchange = this.updatePickerHandler;

  this.PowerSelect.searchTextbox.value = '';
  this.select.value = '';
  this.PowerSelect.container.querySelector('.ficon-chevron-down').className = 'ficon-priority';
  this.btnClear.classList.remove('time-available');
};

TimePicker.prototype.verifySelectedValue = function() {
  var inputNode = this.inputNode;
  var searchTextbox = this.PowerSelect.searchTextbox;

  // If the dropdown opened and closed without selecting, 
  // the value in the powerselect should still be empty
  setTimeout(function() {
    if(!inputNode.value.length)
      searchTextbox.value = '';
  },0);
},

TimePicker.prototype.updateTimeValue = function(event) {
  var eve;
  this.inputNode.onchange = null;
  this.inputNode.value = event.currentTarget.value;
  if(typeof(Event) === 'function') {
    eve = new Event('change');
  }
  else{
    eve = document.createEvent('Event');
    eve.initEvent('change', true, true);
  }
  this.inputNode.dispatchEvent(eve);
  this.btnClear.classList.add('time-available');
  this.inputNode.onchange = this.updatePickerHandler;
  if(this.inputNode.getAttribute('aria-describedby'))
    jQuery(this.inputNode).valid();
};

TimePicker.prototype.updatePicker = function() {
  this.inputNode.onchange = null;
  jQuery(this.select).powerselect('destroy');
  this.select.parentElement.removeChild(this.select);
  this.render();
  this.inputNode.onchange = this.updatePickerHandler;
};

TimePicker.prototype.validation = function() {
  var invalid = this.inputNode.getAttribute('aria-invalid');
  var describedBy = this.inputNode.getAttribute('aria-describedby');
  var triggerElement = this.select.parentElement.querySelector('.timepicker-select > .power-select-trigger');

  this.select.removeAttribute('aria-invalid');
  this.select.removeAttribute('aria-describedby');
  triggerElement && triggerElement.removeAttribute('aria-describedby');

  if(invalid)
    this.select.setAria('invalid', invalid);

  if(describedBy)
    this.select.setAria('describedby', describedBy);
    triggerElement && triggerElement.setAria('describedby', describedBy);

  this.PowerSelect.validated();
}
TimePicker.prototype.replaceDotToColonForTimeString = function(timeString){
  return timeString.replace(".", ":");
}

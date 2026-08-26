/**
 * Sets the date time interval for given two date pickers with given time interval
 * @param {Object} options 
 *      interval            (Number)   Time interval between from and to dates in milliseconds // default: 30 * 60 * 1000 (30 minutes)
 *      step                (Number)   Step value for the time values in time picker. // default: 30
 *      fromDate            (String)   From date input selector
 *      toDate              (String)   To date input selector
 *      fromTime            (String)   From time input selector
 *      toTime              (String)   To time input selector
 *      fromDateContainer   (String)   From date picker container selector
 *      toDateContainer     (String)   To date picker container selector
 *      callback            (Function) Executes the given callback function after date interval operation.
 *      startTime           (Date)     Starts the from date and time with given date object // default: Current Date
 */
function DateInterval(options) {
  this.options = {
    interval: (30 * 60 * 1000),
    step: 30,
    fromDate: '',
    toDate: '',
    fromTime: '',
    toTime: '',
    fromDateContainer: '',
    toDateContainer: '',
    startTime: new Date()
  };
  Object.assign(this.options, options);
  this.init();
}

DateInterval.prototype = {
  init: function () {
    var startDateObj, checkNextDay, currentDay;
    currentDay = new Date(this.options.startTime);
    checkNextDay = new Date(this.options.startTime);
    checkNextDay.setDate(checkNextDay.getDate() + 1);
    checkNextDay.setHours(0, 0, 0, 0);
    if ((checkNextDay.getTime() - currentDay.getTime()) < this.options.interval) {
      currentDay = checkNextDay;
    }
    startDateObj = new Date(this.options.startTime);
    currentDay.setHours(0, 0, 0, 0);
    document.querySelector(this.options.fromDate).setAttribute('data-min', currentDay.toString());
    document.querySelector(this.options.toDate).setAttribute('data-min', currentDay.toString());
    startDateObj = DateUtils.setStartTime(startDateObj, this.options.interval);
    document.querySelector(this.options.fromTime).setAttribute('data-min', startDateObj.toString());
    document.querySelector(this.options.toTime).setAttribute('data-min', this.setEndTime(startDateObj).toString());
    document.querySelector(this.options.fromTime).setAttribute('data-step', this.options.step);
    document.querySelector(this.options.toTime).setAttribute('data-step', this.options.step);
    DatePicker(document.querySelector(this.options.fromDateContainer));
    DatePicker(document.querySelector(this.options.toDateContainer));
    this.bindEvent();
  },

  bindEvent: function () {
    document.querySelector(this.options.fromDate).addEventListener('change', this.executeFunction.bind(this));
    document.querySelector(this.options.fromTime).addEventListener('change', this.executeFunction.bind(this));
    document.querySelector(this.options.toDate).addEventListener('change', this.executeFunction.bind(this));
    document.querySelector(this.options.toTime).addEventListener('change', this.executeFunction.bind(this));
  },

  getEvent: function () {
    var event;
    if (typeof (Event) === 'function') {
      event = new Event('change');
    }
    else {
      event = document.createEvent('Event');
      event.initEvent('change', true, true);
    }
    return event;
  },

  executeFunction: function () {
    this.alignLoanerTimes(
      document.querySelector(this.options.fromDate).value,
      document.querySelector(this.options.fromTime).value,
      document.querySelector(this.options.toDate).value,
      document.querySelector(this.options.toTime).value
    );
    if (typeof this.options.callback === 'function') {
      this.options.callback();
    }
  },

  alignLoanerTimes: function (sdate, stime, edate, etime) {
    var stDate, currDate, checkDate, tempDate, compDate;
    if (sdate !== '') {
      stime = this.getCulturalMeridian(stime);
      stDate = Date.parseExact((sdate + stime), stime !== '' ? DateUtils.DATE_TIME_PARSE_STRING : DateUtils.DATE_PARSE_STRING);
      currDate = new Date(this.options.startTime);
      currDate.setHours(0, 0, 0, 0);
      compDate = Date.parseExact(sdate, DateUtils.DATE_PARSE_STRING);
      if (compDate.getTime() === currDate.getTime()) {
        this.setFromTime(sdate, stime);
      }
      this.setMinTimePair(sdate, stime, edate);
      this.setMinEndDate(sdate, stime);
      if (edate !== '' && etime !== '') {
        etime = this.getCulturalMeridian(etime);
        checkDate = Date.parseExact((edate + etime), etime !== '' ? DateUtils.DATE_TIME_PARSE_STRING : DateUtils.DATE_PARSE_STRING);
        if (checkDate <= stDate) {
          tempDate = this.setEndTime(stDate);
          document.querySelector(this.options.toDate).value = DateUtils.setDatePicker(tempDate);
          document.querySelector(this.options.toTime).value = DateUtils.setTimePicker(tempDate);
          document.querySelector(this.options.toTime).dispatchEvent(this.getEvent());
        }
      }
    }
  },

  // Fix for FS-56989: For Arabic, we need to send time with Arabic meridians, while all other languages will continue to use 'am/pm'. We're using the long meridian format, as our time format is set to 'tt'.
  getCulturalMeridian: function (time) {
    if (time && Date.CultureInfo && Date.CultureInfo.name && Date.CultureInfo.name.indexOf('ar') === 0) {
      return time.replace('am', DateUtils.ARABIC.AM_LONG_MERIDIAN).replace('pm', DateUtils.ARABIC.PM_LONG_MERIDIAN);
    }
    return time;
  },

  //set minimum date for To Date in loaner date pair.
  setMinEndDate: function (sdate, stime) {
    var outputDate = Date.parseExact((sdate + stime), stime !== '' ? DateUtils.DATE_TIME_PARSE_STRING : DateUtils.DATE_PARSE_STRING);
    outputDate = this.setEndTime(outputDate);
    outputDate.setHours(0, 0, 0, 0);
    document.querySelector(this.options.toDate).setAttribute('data-min', outputDate.toString());
  },

  //set minimum time for both from and to time in date pair.
  setMinTimePair: function (sdate, stime, edate) {
    var endDate, fromTime = document.querySelector(this.options.fromTime), toTime = document.querySelector(this.options.toTime),
      checkDate = Date.parseExact(sdate, DateUtils.DATE_PARSE_STRING),
      outputDate = Date.parse(new Date(this.options.startTime));
    outputDate.setHours(0, 0, 0, 0);
    if (checkDate.getTime() === outputDate.getTime()) {
      outputDate = DateUtils.setStartTime(new Date(this.options.startTime), this.options.interval);
    }
    if (fromTime.getAttribute('data-min') !== outputDate.toString()) {
      fromTime.setAttribute('data-min', outputDate.toString());
      fromTime.dispatchEvent(this.getEvent());
    }
    if (stime !== '') {
      outputDate = DateUtils.setStartTime(Date.parseExact((sdate + stime), stime !== '' ? DateUtils.DATE_TIME_PARSE_STRING : DateUtils.DATE_PARSE_STRING), this.options.interval);
    }
    outputDate = this.setEndTime(outputDate);
    if (edate !== '') {
      endDate = Date.parseExact(edate, DateUtils.DATE_PARSE_STRING);
      if (checkDate < endDate) {
        outputDate = endDate;
      }
    }
    if (toTime.getAttribute('data-min') !== outputDate.toString()) {
      toTime.setAttribute('data-min', outputDate.toString());
      toTime.dispatchEvent(this.getEvent());
    }
  },

  //Set From Time for the date pair fields.
  setFromTime: function (sdate, stime) {
    var fromTime,
      currentTime = DateUtils.setStartTime(new Date(this.options.startTime), this.options.interval),
      givenTime = DateUtils.setStartTime(Date.parseExact((sdate + stime), stime !== '' ? DateUtils.DATE_TIME_PARSE_STRING : DateUtils.DATE_PARSE_STRING), this.options.interval);
    fromTime = (stime !== '') ? givenTime : currentTime;
    if (givenTime < currentTime) {
      fromTime = currentTime;
    }
    if (stime !== '') {
      document.querySelector(this.options.fromTime).value = DateUtils.setTimePicker(fromTime);
    }
  },

  //Sets End Time after given minutes in milliseconds.
  setEndTime: function (startDateObj) {
    var endDateObj = Date.parse(startDateObj);
    var time = startDateObj.getTime();
    endDateObj.setTime(time + this.options.interval);
    return endDateObj;
  }
};
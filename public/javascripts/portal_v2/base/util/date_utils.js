/**
 * Date Utility Function for common date and time related activities.
 * TODO: Translations need to be incorporated in future.
 */

var DateUtils = (function () {
  var timeChecker = USER_INFO ? USER_INFO.time_format : PORTAL.time_format;
  var timeFormat = {
    '12h': 'en-US',
    '24h': 'en-GB'
  };
  var timeParser = {
    '12h': 'hh:mmtt',
    '24h': 'HH:mm'
  };
  var datePlaceholder = getDateFormat('datetime_placeholder');
  var dateParser = datePlaceholder && datePlaceholder.replace('DD', 'dd').replace('YYYY', 'yyyy');

  return {
    DATE_PARSE_STRING: dateParser,

    DATE_TIME_PARSE_STRING: dateParser + timeParser[timeChecker],

    ARABIC: {
      AM_LONG_MERIDIAN: 'صباح',
      PM_LONG_MERIDIAN: 'مساء'
    },

    /**
     * Converts Time from 24 hours format to 12 hours.
     * @param {string} time 
     */
    timeConvertor: function (time) {
      if (timeChecker === '12h') {
        var timeSplit = time.split(':');
        var hours = Number.parseInt(timeSplit[0]);
        var minutes = timeSplit[1];
        var amOrPm = hours >= 12 ? 'pm' : 'am';
        hours = (hours % 12) || 12;
        time = ((hours < 10) ? ('0' + hours) : hours) + ':' + minutes + amOrPm;
      }
      return time;
    },

    /**
     * returns the date value based on current date format for date picker.
     * @param {object} date 
     */
    setDatePicker: function (date) {
      var month = date.toLocaleDateString('en-US', { month: '2-digit' });
      var dayDate = date.toLocaleDateString('en-US', { day: '2-digit' });
      var year = date.toLocaleDateString('en-US', { year: 'numeric' });

      if (dayDate.length > 2) {
        dayDate = dayDate.replace(/[^ -~]/g, '');
        month = month.replace(/[^ -~]/g, '');
        year = year.replace(/[^ -~]/g, '');
      }
      var dateValue = datePlaceholder.toLowerCase();
      dateValue = dateValue.replace('mm', month).replace('dd', dayDate).replace('yyyy', year);
      return dateValue;
    },

    /**
     * returns the time value based on current time fromat for time picker.
     * @param {object} date 
     */
    setTimePicker: function (date) {
      var timeVal = this.timePickerSelector(date.toLocaleTimeString(timeFormat[timeChecker], {
        hour: '2-digit',
        minute: '2-digit'
      }).replace(/[^ -~]/g, ''));

      //For IE Where wierd characters gets included for toLocaleTimeString.
      if (timeChecker === '24h' && timeVal.length > 5) {
        timeVal = timeVal.replace(/[^ -~]/g, '');
      }

      if (timeChecker === '12h' && timeVal.length > 8) {
        timeVal = timeVal.replace(/[^ -~]/g, '');
      }
      return timeVal;
    },

    /**
    * Sets Start Time to the nearest 30 minutes from given time in milliseconds.
    * @param {Object} dateObj 
    * @param {Number} interval 
    */
    setStartTime: function (dateObj, interval) {
      var time = dateObj.getTime();
      var reminder = time % interval;
      if (reminder !== 0) {
        dateObj.setTime(time - reminder + interval);
      }
      return dateObj;
    },

    /**
     * Gets the input value from time picker as 12:00 AM. Applies only to 12h format.
     * if its 12:00 AM, output will 12:00am.
     * @param {string} timeString 
     */
    timePickerSelector: function (timeString) {
      if (timeChecker === '12h') {
        var timeSplitter = timeString.split(' ');
        timeSplitter[1] = timeSplitter[1].toLowerCase();
        timeString = timeSplitter.join('');
      }
      return timeString;
    },

    /**
     * Replace all the occurences of given string.
     * @param {string} string 
     * @param {string} source 
     * @param {string} destination 
     */
    stringReplaceAll: function (string, source, destination) {
      return (string && typeof string === 'string') ? string.replace(new RegExp(source, 'g'), destination) : null;
    },

    /**
     * Returns the date and time difference between current date and given date eg:(an hour ago, 2 minutes ago etc..)
     * @param {object} date 
     */
    getTimeDiff: function (date) {
      var givenDate = new Date(date);
      var currentDate = new Date();
      var diff = (currentDate.getTime() > givenDate.getTime()) ? (currentDate.getTime() - givenDate.getTime()) : (givenDate.getTime() - currentDate.getTime());

      function decrementer(timer, condn, value) {
        var counter = 1;
        while (timer >= condn) {
          timer = timer - value;
          counter++;
        }
        return counter;
      }
      var msec = diff;
      var days = Math.floor(msec / 1000 / 60 / 60 / 24);
      var hours = Math.floor(msec / 1000 / 60 / 60);
      var minutes = Math.floor(msec / 1000 / 60);
      var seconds = Math.floor(msec / 1000);
      if (days >= 548) {
        return  I18n.t('date.years', { number: decrementer(days, 548, 365) } );
      }
      if (days >= 320 && days <= 547) {
        return I18n.t('date.a_year');
      }
      if (days >= 45 && days <= 319) {
        return I18n.t('date.months', { number: decrementer(days, 45, 30) } );
      }
      if ((days >= 26 || hours > 600) && days <= 44) {
        return I18n.t('date.a_month');
      }
      if (hours >= 36 && hours <= 600) {
        return I18n.t('date.days', { number: decrementer(hours, 36, 24) } );
      }
      if ((hours >= 22 || minutes > 1260) && hours <= 35) {
        return I18n.t('date.a_day');
      }
      if (minutes >= 90 && minutes <= 1260) {
        return I18n.t('date.hours', { number: decrementer(minutes, 90, 60) } );
      }
      if ((minutes >= 45 || seconds > 2640) && minutes <= 89) {
        return I18n.t('date.an_hour');
      }
      if (seconds >= 90 && seconds <= 2640) {
        return I18n.t('date.minutes', { number: decrementer(seconds, 90, 60) } );
      }
      if (seconds >= 45 && seconds <= 89) {
        return I18n.t('date.a_minute');
      }
      if (seconds === 44) {
        return I18n.t('date.seconds', { number: 44 } );
      }
      if (seconds < 44) {
        return I18n.t('date.few_seconds');
      }
    },

    checkIncludeYear: function (dateObj, dateFormat) {
      var currDate = new Date();
      var yearWithoutHash = {
        'fullDateTimeAt': 'dateTimeWithoutYearAt',
        'dateTimeWithoutSecsAt': 'dateTimeWithoutSecsAndYearAt',
        'dateWithoutTime': 'dateWithoutTimeAndYear'
      };
      if (currDate.getFullYear() === dateObj.getFullYear()) {
        dateFormat = yearWithoutHash[dateFormat];
      }
      return dateFormat;
    },

    format: function (datetime, formatType, showTime) {
      var returnDate = "", dateType = PORTAL.date_format;
      if (datetime) {
        if (datetime.length > 20) {
          datetime = datetime.substr(0, 19);
        }
        var dateObj = Date.parse(datetime);
        formatType = this.checkIncludeYear(dateObj, formatType);
        if (showTime) {
          showTime = (USER_INFO && USER_INFO.time_format) || PORTAL.time_format;
          returnDate = dateObj.toString(FS_DATE_FORMATS[dateType] && FS_DATE_FORMATS[dateType][formatType][showTime]);
        }
        else {
          returnDate = dateObj.toString(FS_DATE_FORMATS[dateType] && FS_DATE_FORMATS[dateType][formatType]);
        }
        return returnDate;
      }
      else {
        return datetime;
      }
    },

    /**
     * Converts the datePart and timePart strings into ISO format with timezone offset
     * Examples:
     *    '2025-04-24', '09:00pm' in 'Asia/Kolkata' timezone -> "2025-04-24T21:00:00+05:30"
     *    '2025-04-24', '09:00pm' in 'America/Chicago' timezone -> "2025-04-24T21:00:00-05:00"
     *    '2025-04-24', '16:30' in 'America/Chicago' timezone -> "2025-04-16T16:30:00-05:00"
     *
     * @param {string} datePart // datePart should be in 'yyyy-MM-dd' format
     * @param {string} timePart // timePart can be either in 12hr or 24 hr format
     * @param {object} options // options object with appendZuluForUtc property, if true, append 'Z' for UTC timezone output
     */
    convertDateToIsoFormat: function (datePart, timePart, options) {
      var appendZuluForUtc = !!(options && options.appendZuluForUtc);
      const timeZone = window.USER_TIMEZONE || PORTAL.account_timezone;  // consider user timezone if present else account timezone
      const is12Hour = /am|pm/i.test(timePart);
      const [year, month, day] = datePart.split('-').map(Number);
      let hour, minute, meridian;

      // extract hour, minute and meridian parts
      if (is12Hour) {
        const match = timePart.match(/(\d+):(\d+)(am|pm)/i);
        if (!match) return null;

        [, hour, minute, meridian] = match;
        hour = parseInt(hour, 10);
        minute = parseInt(minute, 10);
        if (meridian.toLowerCase() === 'pm' && hour !== 12) hour += 12;   // convert 12 hr format to 24 hr format
        if (meridian.toLowerCase() === 'am' && hour === 12) hour = 0;
      } else {
        const match = timePart.match(/(\d+):(\d+)/i);
        if (!match) return null;

        [, hour, minute] = match;
        hour = parseInt(hour, 10);
        minute = parseInt(minute, 10);
      }

      // Pad values
      const yyyy = String(year);
      const MM = String(month).padStart(2, '0');
      const dd = String(day).padStart(2, '0');
      const HH = String(hour).padStart(2, '0');
      const mm = String(minute).padStart(2, '0');
      const ss = '00';

      // Build ISO date string in local time
      const localIso = `${yyyy}-${MM}-${dd}T${HH}:${mm}:${ss}`;
      const date = new Date(localIso);

      // Create Date in given timezone using Intl
      const formatter = new Intl.DateTimeFormat('en-US', {
        timeZone,
        timeZoneName: 'shortOffset',
        hour12: false,
        year: 'numeric',
        month: '2-digit',
        day: '2-digit',
        hour: '2-digit',
        minute: '2-digit',
        second: '2-digit',
      });

      const parts = formatter.formatToParts(date);  // Break down the date into different parts like month, day, timezone etc.
      const offsetPart = parts.find(p => p.type === 'timeZoneName');
      const offset = offsetPart ? offsetPart.value : 'GMT+00:00';

      // Get the offset in +05:30 format
      const formattedOffset = offset.replace('GMT', '').replace(/^([+-])(\d{1,2})(:\d{2})?$/, (_, sign, h, m = ':00') => {
        return `${sign}${h.padStart(2, '0')}${m}`;
      });

      if (appendZuluForUtc && (timeZone.toLowerCase()).includes('utc')) {
        return `${yyyy}-${MM}-${dd}T${HH}:${mm}:${ss}Z`;
      }

      return `${yyyy}-${MM}-${dd}T${HH}:${mm}:${ss}${formattedOffset}`;
    },

    /**
     * Parses an ISO date string (with timezone) and returns local date and time strings
     * in the user's timezone and format for use in date/time pickers.
     * @param {string} isoString - ISO date string (e.g., 2025-04-24T21:00:00+05:30) or date only string
     * @returns {Object} { date: 'dd-MM-yyyy', time: 'HH:mm' or 'hh:mm am/pm' }
     */
    parseIsoToUserTimezoneDateTime: function(isoString) {
      if (!isoString) return { date: '', time: '' };
      // Check if isoString has a time part (Txx:xx)
      var hasTime = /T\d{2}:\d{2}/.test(isoString);
      if (!hasTime) {
        // Just a date, return as-is for date, empty for time
        return { date: this.setDatePicker(new Date(isoString)), time: '' };
      }
      var timeZone = window.USER_TIMEZONE || PORTAL.account_timezone;
      var dateObj = new Date(isoString);
      // Get date parts in user's timezone
      var dateFormatter = new Intl.DateTimeFormat('en-CA', {
        timeZone: timeZone,
        year: 'numeric',
        month: '2-digit',
        day: '2-digit'
      });
      var dateParts = dateFormatter.formatToParts(dateObj);
      var year = dateParts.find(p => p.type === 'year').value;
      var month = dateParts.find(p => p.type === 'month').value;
      var day = dateParts.find(p => p.type === 'day').value;
      // Get time parts in user's timezone
      var timeFormat = (USER_INFO ? USER_INFO.time_format : PORTAL.time_format) === '12h' ? { hour: '2-digit', minute: '2-digit', hour12: true } : { hour: '2-digit', minute: '2-digit', hour12: false };
      var timeFormatter = new Intl.DateTimeFormat('en-US', Object.assign({ timeZone: timeZone }, timeFormat));
      var timeParts = timeFormatter.formatToParts(dateObj);
      var hour = timeParts.find(p => p.type === 'hour').value;
      var minute = timeParts.find(p => p.type === 'minute').value;
      var dayPeriod = timeParts.find(p => p.type === 'dayPeriod');
      var timeStr = `${hour}:${minute}`;
      if (dayPeriod) timeStr += ' ' + dayPeriod.value.toLowerCase();
      // Format for pickers using extracted values
      var dateStr = `${year}-${month}-${day}`;
      var pickerDate = this.setDatePicker(new Date(dateStr));
      var pickerTime = this.timePickerSelector(timeStr);
      return { date: pickerDate, time: pickerTime };
    }
  }
})();


function getFormatedDate(options) {
  var datetime = options['datetime'];
  var formatType = options['formatType'];
  var showTime = options['showTime'];
  var returnDate = "", dateType = PORTAL.date_format;
  if (datetime) {
    if (datetime.length > 20) {
      datetime = datetime.substr(0, 19);
    }
    var dateObj = Date.parse(datetime);
    if (options['checkCurrentYear']) {
      formatType = DateUtils.checkIncludeYear(dateObj, formatType);
    }
    showTime = showTime ? ((USER_INFO && USER_INFO.time_format) || PORTAL.time_format) : 'notime';
    returnDate = dateObj.toString(FS_DATE_FORMATS[dateType] && FS_DATE_FORMATS[dateType][formatType][showTime]);
    return returnDate;
  }
  else {
    return datetime;
  }
}

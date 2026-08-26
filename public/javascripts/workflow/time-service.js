function WFTIMEService() {

  var minutesInHour = 60, minutesInDay = 1440;

  function toMinutes(hrs, mins) {
    return (hrs * minutesInHour) + mins;
  }

  function toTimeFormat(time) {
    time = moment(time, 'HH:mm', true).format('HH:mm:ss.SSS');
    return time === 'Invalid date' === 0 ? '' : time + 'Z';
  }

  function toTwentyFourHrFormat(timeString) {
    var formattedTime = moment(timeString, ['HH:mm', 'hh:mm A']).format('HH:mm');
    return formattedTime === 'Invalid date' ? '' : formattedTime;
  }

  function toAMorPMFormat(timeString) {
    var formattedTime = moment(timeString, ['HH:mm', 'hh:mm A']).format('hh:mm A');
    return  formattedTime === 'Invalid date' ? '' : formattedTime;
  }

  function constructTimeString(startTime, endTime, step, twentyFourHrFormat, timeOptions) {
    for(var timeInMins = startTime; timeInMins < endTime; timeInMins += step) {
      var hrs = parseInt(timeInMins / minutesInHour, 10);
      var mins = timeInMins % minutesInHour;
      var time = hrs + ":" + mins;
      var timeString = twentyFourHrFormat ? toTwentyFourHrFormat(time) : toAMorPMFormat(time);
      timeOptions.push(timeString);
    }
    return timeOptions;
  }

  function generateTimeSeriesInRange(startTimeInMins, endTimeInMins, stepInMins, twentyFourHrFormat) {
    var timeSeries = [];
    if(startTimeInMins < endTimeInMins) {
      endTimeInMins = Math.min(endTimeInMins, minutesInDay);
      return constructTimeString(startTimeInMins, endTimeInMins, stepInMins, twentyFourHrFormat, timeSeries);
    }
    endTimeInMins = Math.min(endTimeInMins, startTimeInMins);
    timeSeries = constructTimeString(startTimeInMins, minutesInDay, stepInMins, twentyFourHrFormat, timeSeries);
    return constructTimeString(0, endTimeInMins, stepInMins, twentyFourHrFormat, timeSeries);
  }

  return {
    toMinutes: toMinutes,
    toTimeFormat: toTimeFormat,
    toTwentyFourHrFormat: toTwentyFourHrFormat,
    toAMorPMFormat: toAMorPMFormat,
    constructTimeString: constructTimeString,
    generateTimeSeriesInRange: generateTimeSeriesInRange
  }
}

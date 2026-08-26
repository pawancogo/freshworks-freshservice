/*
  Plugin to handle frontend errors and logs

  Supported log types: ['trace', 'debug', 'warn', 'info', 'audit', 'error', 'exception']
  
  Usage: 
    For Exception:
      FELogger.captureException(errorEventData); // use this for window.onerror event listener or ember custom error event to capture all erorrs

    For Errors:
      FELogger.error(data); // to capture errors in try/catch block
  
    For Info:
      FELogger.info(data);

    For Warn:
      FELogger.warn(data);

    For Trace:
      FELogger.trace(data);

    For Debug:
      FELogger.debug(data);

    For Audit:
      FELogger.audit(data); // use audit cautiously without bloating the logs

    To stop capturing/ sending logs for an account, we can set the log level using:
      FELogger.setLogLevel(n);
      Here, `n` is the minimum log level from which logs are allowed to capture (see `LOG_LEVEL_MAPPER`).
*/

var FELogger = (function (){
  var CONSTANTS = {
    DEBOUNCE_DELAY: 10*1000, // 10 sec
    LOG_LEVEL_MAPPER: {
      'trace': 1,
      'debug': 2,
      'warn': 3,
      'info': 4,
      'audit': 9,
      'error': 10,
      'exception': 11,
      'off': 99
    },
    META_MAPPER: {
      c_type: 'app_type',
      c_ver: 'app_v',
      c_pod: 'acc_region',
      c_ac_id: 'acc_id',
      c_u_id: 'user_id'
    },
    CONFIG: function(){
      if(!window.analyticsCollectorConfig) return false;

      var trigmetryAdapter = window.analyticsCollectorConfig.scheduler.metricsAdapters.find(a => a.name === 'trigmetry');
      return {
        ENDPOINT: trigmetryAdapter.options.endpoint.replace('analytics', '_logs'),
        AUTHTOKEN: trigmetryAdapter.options.authToken
      }
    }()
  };
  var methods = {},
      timer = null,
      last_error_msg = '',
      log_level = CONSTANTS.LOG_LEVEL_MAPPER.trace; // default: supports all types

  var LOGS = [],
      ANALYTICS_DATA = [];

  function _logRequest(options) {
    var { requestType, url, headers, data: body } = options;
    if (window.fetch) {
      return fetch(url, {
        method: requestType,
        headers,
        body: body,
      });
    } else {
      return new Promise(function (resolve, reject) {
        var req = new XMLHttpRequest();
        req.open(requestType, url);
        Object.keys(headers).forEach(function(attr) {
          req.setRequestHeader(attr, headers[attr]);
        });
        req.onload = function () {
          if (req.status == 200) {
            resolve(req.response);
          } else {
            reject(Error(req.statusText));
          }
        };
        req.send(body);
      });
    }
  }

  function _prepareLog(event, type){
    if(type === 'exception'){
      // to prevent sending same error again
      last_error_msg = event.error && event.error.message;

      return {
        "e_ts": new Date().getTime(),
        "msg": event.message,
        "err_type": type,
        "err_stack": event.error && event.error.stack,
        "err_msg": event.error && event.error.message,
        "c_url": window.location.href.replace(window.location.origin, ''),   // current page url
        "c_filename": event.filename && event.filename.replace(window.location.origin, ''),   // error script file name
        "c_lineno": event.lineno,
        "c_colno": event.colno
      }
    }
    else{ // for all other types of logs
      return {
        "e_ts": new Date().getTime(),
        "msg": event.message,
        "err_type": type,
        "c_url": window.location.href.replace(window.location.origin, '')   // current page url
      }
    }
  }

  function _collectUiTrace(type){
    var ui_trace = {
        element: {}
    }

    ui_trace['screen'] = {
      c_sc_w: window.innerWidth,
      c_sc_h: window.innerHeight,
      c_sc_r: window.devicePixelRatio
    }

    // send element trace based on user interaction using Analytics
    if(type === 'exception') {
      var ui_events_trace = [];
      ANALYTICS_DATA.forEach(function(payload){
        if(payload.elements_chain && payload.action){
          ui_events_trace.push({
            hierarchy: payload.elements_chain,
            event: payload.action,
            id: payload.id
          })
        }
      });
      ui_trace['element']['c_ui_events_trace'] = ui_events_trace;
      ANALYTICS_DATA = []; // clear Analytics DATA once it is used for exception log
    }

    return Object.assign(ui_trace.screen, ui_trace.element);
  }

  // get meta data based on FW_RUM data
  function _getMetaInfo(){
    var fw_rum_meta = (FW_RUM.analyticsScheduler && FW_RUM.analyticsScheduler.adapters[0].userContext) || {},
        meta = JSON.parse(JSON.stringify(fw_rum_meta));

    // rename meta keys as per haystack schema
    Object.keys(CONSTANTS.META_MAPPER).forEach(function(key){
      if(meta.hasOwnProperty(key)){
        meta[CONSTANTS.META_MAPPER[key]] = meta[key];
        delete meta[key];
      }
    });
    return meta;
  }

  function _addLogs(data){
    if(data.length){
      LOGS.push(...data)
    }
    else{
      LOGS.push(data);
    }
  }

  function _cleanLogs(){
    LOGS = [];
  }

  function _debounceSend(){
    if(timer !== null) return;

    timer = setTimeout(function(){
      clearTimeout(timer);
      timer = null;
      _sendLogs(LOGS).then(function(){
        _cleanLogs();
      });
    }, CONSTANTS.DEBOUNCE_DELAY);
  }

  methods.pushAnalyticsData = function(payload){
    ANALYTICS_DATA.push(payload);
    if(ANALYTICS_DATA.length > 5){
      ANALYTICS_DATA.shift();
    }
  }

  methods.getLogLevel = function(){
    return log_level;
  }

  methods.setLogLevel = function(level){
    log_level = CONSTANTS.LOG_LEVEL_MAPPER[level] || log_level;
  }

  methods.trace = function(traceLog) {
    _process('trace', traceLog);
  }

  methods.debug = function(debugLog) {
    _process('debug', debugLog);
  }

  methods.info = function(infoLog) {
    _process('info', infoLog);
  }

  methods.audit = function(auditLog) {
    _process('audit', auditLog);
  }

  methods.warn = function(warnLog) {
    _process('warn', warnLog);
  }

  methods.error = function(errorLog) {
    _process('error', errorLog);
  }

  methods.captureException = function(event) {
    // format custom ember error
    if(!event.type){
      event = {
        error: event
      }
    }
    _process('exception', event);
  }

  function _process(type, log){
    if (!log) return false;

    // format log object
    if(type !== 'exception'){
      log = {
        message: log
      }
    }

    // only send logs based on allowed log levels
    if(!(CONSTANTS.LOG_LEVEL_MAPPER[type] >= log_level)){
      return;
    }

    // prevent sending same error again, if it is captured repeatedly
    if(last_error_msg === (log.error && log.error.message)){
      return;
    }

    var data = _prepareLog(log, type);

    if(data){
      data = Object.assign(data, _collectUiTrace(type)); // combine error log and ui trace data
      _addLogs(data);
      _debounceSend();
    }
  }

  function _sendLogs(data) {
    if (!data || !CONSTANTS.CONFIG) return;

    var meta = _getMetaInfo();

    return _logRequest({
      requestType: 'POST',
      url: CONSTANTS.CONFIG.ENDPOINT,
      headers: {
        'Content-type': 'application/json',
        'x-auth-token': CONSTANTS.CONFIG.AUTHTOKEN,
      },
      data: JSON.stringify({
        meta: meta,
        events: data
      }),
    });
  }

  return methods;
}());

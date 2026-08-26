/* eslint-disable */
(function() {
  window.perfTime = function() {
    return Math.round(performance.now() * 100) / 100;
  }
  // Start bootstrapping
  window.__PREFETCHED = { xhr: {}, data: {} };
  window.__PREFETCHED.isDataCached = false;

  var triggerEvent = function(name) {
    var event = document.createEvent('Event');
    event.initEvent('prefetch_' + name, true, true);
    document.dispatchEvent(event);
  };

  var makeRequest = function(name, url) {
    if(!window.__PREFETCHED.xhr[name]) {
      var xhr = new XMLHttpRequest();
      xhr.open('GET', url);
      xhr.withCredentials = true;
      xhr.responseType = 'json';
      xhr.onload = function(response) {
        var targetData = response.target.response;
        window.__PREFETCHED.data[name] = (typeof targetData === 'object') ? targetData : JSON.parse(targetData);
        triggerEvent(name);
      };
      xhr.send();
      window.__PREFETCHED.xhr[name] = xhr;
    }
  };

  makeRequest('currentAccount', '/api/_/bootstrap/account');
  makeRequest('currentUser', '/api/_/bootstrap/me');
}());

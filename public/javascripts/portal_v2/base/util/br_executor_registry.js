var BRExecutorRegistry = (function () {
  var _executors = {};

  return {
    register: function (executor, options = {}) {
      var itemId = options.itemId;
      _executors[itemId] = executor;
      return executor;
    },

    getExecutor: function (options = {}) {
      var itemId = options.itemId;
      if(itemId && _executors[itemId]) {
        return _executors[itemId] ;
      }

      // fallback: single-item SR pages using window global
      // TODO: remove window.serviceRequestBRFormValidator logic from other pages and remove this.
      return window.serviceRequestBRFormValidator || window.editServiceRequestBRFormValidator || null;
    },

    getExecutorByItemId: function (itemId) {
      return _executors[itemId] || null;
    },

    removeExecutorByItemId: function (itemId) {
      delete _executors[itemId];
    },

    clearAllExecutors: function () {
      _executors = {};
    }
  };
})();
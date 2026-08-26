/**
 * Helper Method for handling Toaster Messages.
 */
function FSToastr(content, isLive, isImmediate) {
  this.TIMEOUT = 25000;
  this.isImmediate = isImmediate;
  this.init(content, isLive);
}

FSToastr.prototype = {

  constructor: FSToastr,

  /**
   * Initiates Toastr component with given options.
   * @param {object} content 
   * @param {boolean} isLive 
   */
  init: function(content, isLive) {
    if(!(content.length)) {
      content = [content];
    }
    this._internalCreate(content, isLive);
    if(isLive) {
      var _removeToaster = this._removeToaster;
      setTimeout(function() {
        for (var cont = 0; cont < content.length; cont++) {
          _removeToaster.call(document.getElementsByClassName('toast-close-button')[0]);
        }
      }, this.TIMEOUT);
    }
  },

  /**
   * Removes Toaster from the document.
   */
  _removeToaster: function() {
    var element = this.length > 0 ? this[0] : this;
    var toastElement = element.parentNode && element.parentNode.parentNode;
    toastElement && toastElement.classList.remove('active');
    setTimeout(function() {
      toastElement && toastElement.parentNode && toastElement.parentNode.removeChild(toastElement); 
    }, 300);
  },

  /**
   * Creates Toaster with the given array of messages and type. Appends to the document 
   * if Toast container is already present or else creates new one.
   * @param {Array} contentArray 
   */
  _internalCreate: function(contentArray, isShow) {
    var _renderToastr = this._renderToastr.bind(this);
    if(this.isImmediate)
      _renderToastr(contentArray, isShow);
    else
      setTimeout(function() {
        _renderToastr(contentArray, isShow);
      }, 1000);
  },

  _renderToastr: function(contentArray, isShow) {
    var typeClasses = {
      error: 'toast-error ficon-toast-error',
      success: 'toast-success ficon-toast-success',
      warning: 'toast-warning ficon-toast-warning',
      info: 'toast-info ficon-toast-info'
    };
    var progressTypeClasses = {
      error: 'toast-error-progress',
      success: 'toast-success-progress',
      warning: 'toast-warning-progress',
      info: 'toast-info-progress'
    };
    for (var content = 0; content < contentArray.length; content++) {
      $('#toast-container').append(PARTIALS['fs-toastr']({
        msg: contentArray[content].message,
        type: typeClasses[contentArray[content].type],
        progressType: progressTypeClasses[contentArray[content].type],
        isShow: isShow
      }));
    }
    var _removeToaster = this._removeToaster;
    $('.toast-close-button').click(function() {
      _removeToaster.call(this);
    });
  },

  /**
   * Destroys if Toaster is present.
   */
  destroy: function() {
    this._removeToaster.call(document.getElementsByClassName('toast-close-button'));
  }
};
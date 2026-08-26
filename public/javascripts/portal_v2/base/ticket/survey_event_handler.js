var SurveyServEventHandler = function (options) {
  this.ticketId = options.data.ticketId;
  this.surveyResultId = options.data.surveyResultId;
  this.surveyServOrigin = options.data.surveyOrgin;

  this.handleSurveyServIframeEventHandler = this.handleSurveyServIframeEvent.bind(this);
  this.init();
}

SurveyServEventHandler.prototype = {
  init: function () {
    this.bindEvents();
  },

  bindEvents: function () {
    window.addEventListener('message', this.handleSurveyServIframeEventHandler);
  },

  unBindEvents: function () {
    window.removeEventListener('message', this.handleSurveyServIframeEventHandler);
  },

  handleSurveyServIframeEvent: function (event) {
    if (event.origin !== this.surveyServOrigin) {
      return;
    }

    if (event.data && event.data.name === 'survey_eux:on-load-success') {
      this.handleSurveyLoadSuccess();
    }
  },

  handleSurveyLoadSuccess: function () {
    var iframeWindow = $('#survey-serv-iframe')[0].contentWindow;
    var self = this;
    performServerCall({
      type: "GET",
      url: API_URLS.surveys.response
        .replace('[ticket_id]', this.ticketId)
        .replace('[result_id]', this.surveyResultId)
    }).then(function (response) {
      var surveyResponseData = Object.assign({}, response, {
        component: 'response',
        product: 'freshservice',
        theme: 'light'
      });
  
      iframeWindow.postMessage({
        name: 'survey_eux:init',
        data: surveyResponseData
      }, self.surveyServOrigin);
  
      $('.feedback-show-loader').hide();
      $('#survey-serv-iframe').show();
    }).catch(function () {
      var message = I18n.t('portal.common.something_went_wrong');
      new FSToastr({
        message,
        type: 'error'
      }, true);
    });
  }
}

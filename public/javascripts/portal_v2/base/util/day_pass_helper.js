var dayPassUtils = {
 showConsumeDayPassModal : function(url) {
  var dayPassConsumptionModal = FSModal({
    modal_class: 'daypass-modal',
    template: 'daypass_modal_content',
    submit_label: I18n.t('portal.day_pass.consume_day_pass'),
    submit_callback: function(){
      var consumeDayPassApi = dayPassUtils.consumeDayPass(url);
      consumeDayPassApi.finally(() => {
        dayPassConsumptionModal.hide();
      });
    },
   });
 },
 initNoDayPassModal: function() {
  var noDayPassModal = FSModal({
    modal_class: 'daypass-modal',
    template: 'no_daypass_modal_content',
    hide_cancel_button: true,
    submit_label: I18n.t('portal.day_pass.got_it'),
    submit_callback: function(){
      noDayPassModal.hide();
    }.bind(this)
  });
 },
 consumeDayPass: function(url) {
  url = url || '/a/dashboard';
  return performServerCall({
    url: '/support/agent_portal/view',
    type: 'GET'
  }).then(function(response){
    if(response.success) {
      window.open(url, '_self');
    }
  }).catch(function(err) {
    if(err.status == 403) {
      // Calling it after consumption modal closes
      setTimeout(()=> {
       dayPassUtils.initNoDayPassModal();
      })
    } else {
      FSToastr && new FSToastr({
        message: I18n.t('portal.internal_server_error.server_error_title'), 
        type: "error"
      }, true, true);
    }
    console.log(err);
  })
 }
};
function ctiEventListener(ev) {
  var data = ev.data
  // if(ev.origin != screenPop.iframeHost){
  //   return;
  // }
  if(data.action == "show_softphone"){
    var $target  = jQuery('#cti_softphone_icon');
    jQuery('.cti-widget').data('popupbox').toggleTarget($target, false);
  } else if(data.action == "open_ticket") {
    window.open('/a/tickets/'+data.value, '_blank');
  } else if (data.action == "open_contact") {
    var contact_path = "/itil/requesters/" + data.value;
    jQuery.pjax({url: contact_path, container: '#body-container', timeout: -1});
  }
}
jQuery(document).on('ready', function() {
    window.addEventListener ? window.addEventListener("message", ctiEventListener, false) : window.attachEvent("onmessage", ctiEventListener);
});
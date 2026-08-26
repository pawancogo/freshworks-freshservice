/*
  * Custom Events for each action in Portal
  * Used for Portal Customisations
*/


var FSEVENTS = {
  MENUOPEN                 : 'MenuOpen',
  MENUCLOSE                : 'MenuClose',

  PAGEUPDATE               : 'PageUpdate',
  PAGECHANGE               : 'PageChange',

  SEARCHOPEN               : 'SearchOpen',
  SEARCHRESULTS            : 'SearchResult',
  SEARCHCLOSE              : 'SearchClose',

  ATTACHMENTLOAD           : 'AttachmentLoad',
  ATTACHMENTDONE           : 'AttachmentDone',

  SIDEMODALOPEN            : 'SideModalOpen',
  SIDEMODALRENDERED        : 'SideModalRendered',
  SIDEMODALCLOSED          : 'SideModalClosed',

  MODALOPEN                : 'ModalOpen',
  MODALCLOSE               : 'ModalClose',

  SELECTOPEN               : 'SelectOpen',
  SELECTCLOSE              : 'SelectClose',
  SELECTREMOTEDATARENDERED : 'SelectRemoteDataRendered',
  SELECTINITIATED          : 'SelectInitiated',

  PAGELESSUPDATE           : 'NewContent'
};

var DEFAULT_EVENT_OPTS = {
  event: FSEVENTS.PAGEUPDATE,
  detail: null,
  element: document
}

var n = (function() {
  // Polyfill for Custom Events - For IE
  if ( typeof window.CustomEvent === "function" ) return false;

  function CustomEvent ( event, params ) {
    params = params || { bubbles: false, cancelable: false, detail: null };
    var evt = document.createEvent( 'CustomEvent' );
    evt.initCustomEvent( event, params.bubbles, params.cancelable, params.detail );
    return evt;
  }

  window.CustomEvent = CustomEvent;
})();



// Triggers Event on provided options
function triggerFSEvent(opts) {
  opts = Object.assign({}, DEFAULT_EVENT_OPTS, opts);

  //jQuery trigger is used to Support dynamic element event listners in jquery
  if(CUSTOM_EVENTS_ON_JQUERY) {
    jQuery(opts.element).trigger({
      type: opts.event, 
      detail: opts.detail
    });
  }
  else {
    var newEvent = new CustomEvent(opts.event, {detail: opts.detail});
    opts.element.dispatchEvent(newEvent);
  }
}

function triggerEvent(element, eventName, detail) {
  var evt = new CustomEvent("HTMLEvents", {detail: detail});
  var canBubbles = eventName === 'change';
  evt.initEvent(eventName, canBubbles, true);
  element.dispatchEvent(evt);
}
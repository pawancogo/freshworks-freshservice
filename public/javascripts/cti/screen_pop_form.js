var ScreenPop;
(function ($) {
  "use strict";
  
  ScreenPop = function () {
  };

  ScreenPop.prototype = {
    inTicketDetailsPage: function(){
      var TICKET_PAGE_REGEX = /\/a\/tickets\/\d+/;
      return !!TICKET_PAGE_REGEX.exec(location.pathname);
    },
    inContactDetailsPage: function() {
      var CONTACT_PAGE_REGEX  = /\/(users|contacts)\/.*/;
      return !!CONTACT_PAGE_REGEX.exec(location.pathname);
    },
    
    click_to_dial: function (){
      //this object belongs to the .can_make_calls div
      var requester_number = $(this).data('phoneNumber').toString();
      var ticketId;
      var requesterId;
      if( screenPop.inTicketDetailsPage() ) {
        ticketId = TICKET_DETAILS_DATA.displayId;
      }

      if( screenPop.inContactDetailsPage() ) {
        requesterId = $('form.edit_user').find(':input[id="userid"]').val();
      }
      $.ajax({
        url: '/integrations/cti/screen_pop/click_to_dial',
        data: {requester_number: requester_number, ticket_id: ticketId, requester_id: requesterId},
        dataType: "json",
        type: 'POST',
        error: function (data) {
          console.log("Unable to place call");
        }
      });
    },
  };
}(jQuery));

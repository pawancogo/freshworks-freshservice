!(function($){

  this.sideModal = function(){};

  sideModal.prototype = {

    initialize: function(className){
      this.openModal(className);
      this.closeModal(className);
      var $modalDOM = $('#sideModal-wrapper.' + className);
      $modalDOM.find('.sideModal')
          .off('scroll')
          .on('scroll', function(){
            $modalDOM.find('.header-sideModal').toggleClass('header-box',($modalDOM.find('.sideModal').scrollTop() != 0));
          });
    },

    openModal: function(className) {
      var $modalDOM = $('#sideModal-wrapper.' + className);
      var direc = (getHtmlDirection() === "rtl") ? "left" : "right";
      $modalDOM.detach().appendTo('body').queue(function(){
        $modalDOM.show('slide',{direction: direc}, 500,function(){
          setTimeout(function(){
            $modalDOM.find(".footer-sideModal, .header-sideModal, .close-sideModal").addClass('position-fixed');  
          },500);
          $('body').addClass('sideModal-open');
          $modalDOM.addClass('opened');
        });
        $(this).dequeue();
      });
      // hide scrollToTop floating button on slide open
      var $scrollToTop = jQuery('body i#scroll-to-top');
      $scrollToTop.hasClass('visible') && $scrollToTop.css('display', 'none');
    },

    closeModal: function(className) {
      var $modalDOM = $('#sideModal-wrapper.' + className);
      var direc = (getHtmlDirection() === "rtl") ? "left" : "right";
      $('.close-sideModal, .close-sideModal-btn').off().click(function(){
        $modalDOM.removeClass('opened');
        $modalDOM.find(".footer-sideModal, .header-sideModal, .close-sideModal").removeClass('position-fixed');
        $modalDOM.hide('slide', {direction: direc}, 500, function(){
            $('body').removeClass('sideModal-open');
          $('.ui-effects-wrapper').remove(); //remove any unwanted wrapper due to change in dom before animation is over
        });
        // show scrollToTop floating button on slide close
        var $scrollToTop = jQuery('body i#scroll-to-top');
        $scrollToTop.hasClass('visible') && $scrollToTop.css('display', 'block');
      });
    },

    destroy: function(className){
      $('body').removeClass('sideModal-open');
      $('#sideModal-wrapper.' + className).remove();
    }
  };

  function getHtmlDirection(){
    return $("html").attr("dir");
  }

})(window.jQuery);
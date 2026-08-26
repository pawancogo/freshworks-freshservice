/*
  author: Ruphaa

  This plugin is used to introduce banners.
  
  Working:
  By initializing this plugin to a DOM element, this will append the banners to the initialized element

  Usage:

  Options provided for customization

  type: warning, info, success, error.    ----> Type of banner
  canClose: Boolean                       -----> Whether to provide close button or not
  multiple: Boolean                       -----> Whether to replace the existing banner or append below it
  timeout: Integer                        -----> How long should the banner be visible?    
  
  Example:
    <div id="banner"></div>

    jQuery('#banner').fsBanner({
      content: 'Yaay! Successfully initialized the plugin',
      canClose: true,
      type: 'success',
      multiple: true,
      timeout: 10000
    });

*/

(function($){


  $.fn.fsBanner = function(options) {

    // Default Configuration
    var settings = $.extend({
      type: 'info',
      canClose: true,
      multiple: false,
      timeout: 20000
    }, options);

    var closeHTML = "<span class='fs-close'></span>";

    var bannerClasses = 'fs-banner ' + settings.type;

    var bannerInnerHTML = "<div class='banner-content'>"+settings.content+"</div>"+(settings.canClose ? closeHTML : '');

    var bannerHTML = "<div class='"+bannerClasses+"' data-ts="+(Date.now() + Math.floor(Math.random() * 15))+">"+bannerInnerHTML+"</div>";

    if(!settings.multiple) {
      this.find('.fs-banner').remove();
    }

    (this.find('.fs-banner').length) ?
          this.find('.fs-banner:last').after(bannerHTML) :
          this.prepend(bannerHTML);


    // Set timeout to fade off the banner - only if it's provided with Close option
    if(settings.canClose && settings.timeout) {
      setTimeout($.proxy(function() {

        this.find('[data-ts="'+$(bannerHTML).data('ts')+'"]').fadeOut('2000');

      }, this), settings.timeout);
    }

    // Event handler for banner close event
    this.on('click', '.fs-close', function(e) {

      e.preventDefault();
      var $parentEl = $(e.currentTarget).parent('.fs-banner');
      $parentEl.fadeOut('2000');
      if ( settings.onClose ) {
        settings.onClose(e);
      }
    });

  };

})(jQuery);
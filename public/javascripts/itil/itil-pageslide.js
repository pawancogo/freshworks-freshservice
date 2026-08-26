// Slidebar menu with animation 
(function( $ ){
  $.fn.customslide = function(options) {
    var defaultMargin = 'margin-right';
    if(jQuery('html').attr('dir') === 'rtl')
    	defaultMargin = 'margin-left';
    var settings = $.extend({ width:false, direction:'left', duration:"faster", sliderOpen:false }, options);
    return this.each(function() {
		$this = $(this);
		$slider = $($this.attr("href"));
		$parent = $($this.data("parent"));
		if(!settings.sliderOpen)
			$slider.css({'display':'block'});
		else
			$slider.css({'display':'none'});
		$parent.show();

		var el = get_common_ancestor($slider, $parent);
		var cookie_name = settings.cookieName;

		settings.sliderOpen? $this.parent().hide() :  $this.parent().show();

		$this.click(function(ev){
			ev.preventDefault()
			setCookie(cookie_name, false, 365);
			toggle_slide()
		});

    	$("[data-dismiss=slider]").click(function(ev){
    		ev.preventDefault();
      		setCookie(cookie_name, true, 365);
      		$this.parents('.page-filter').show();        
	        toggle_slide(false);
    	});

      	
      	
      	toggle_slide(settings.sliderOpen);
      	settings.sliderOpen? $(el).data("sliderOpen", false) :   $(el).data("sliderOpen", true);

      	function toggle_slide(slide_open){
      		var slideComplete = settings.slideComplete;
      		var org_width = 300;
	    	var slide_open = slide_open || $(el).data("sliderOpen")
	      	if(slide_open){
		      	$slider.css({'display' : 'block'})
		        $slider.animate({ width: org_width }, { complete: function(){ slideComplete && slideComplete(); }, duration: settings['duration'], "easing": "easeOutExpo",  })
		        var animateObj = {"width" : "100%"}
		        if(!(jQuery.browser.msie || jQuery.browser.msedge))
			     	animateObj[defaultMargin] = org_width+ 2 +"px";
			    $parent.animate(animateObj, { duration: settings['duration'] , "easing": "easeOutExpo"})	
			    if(jQuery('html').attr('dir') === 'rtl')
		        	$(el).animate({"padding-left" : "300px"},{ duration: settings['duration'] , "easing": "easeOutExpo"});
		    	else
		    		$(el).animate({"padding-right" : "300px"},{ duration: settings['duration'] , "easing": "easeOutExpo"});
		        $(el).data("sliderOpen", false)
		        $this.parent().hide();
		    }else{
		    	$slider.animate({width: org_width }, { complete: function(){ slideComplete && slideComplete() },duration: settings['duration'] , "easing": "easeOutExpo"})		    	
		    	$slider.css({'display':'none'})
		      	var animateObj = {"width" : "100%"}
			     	animateObj[defaultMargin] = 0; 
		     	$parent.animate(animateObj, { duration: settings['duration'] , "easing": "easeOutExpo"}) 	
		     	if(jQuery('html').attr('dir') === 'rtl')
		        	$(el).animate({"padding-left" : "0px"},{ duration: settings['duration'] , "easing": "easeOutExpo"});
		    	else
		    		$(el).animate({"padding-right" : "0px"},{ duration: settings['duration'] , "easing": "easeOutExpo"});
		      	$(el).data("sliderOpen", true)
		        $this.parent().show();
		    }
      	}
    })
  }

  $.fn.invokeitilslide = function(options){
  	if(getCookie(options.cookieName) == "true"){
       this.customslide($.extend({sliderOpen:false }, options));
    }
    else{
      setCookie(options.cookieName, false, 365);
      this.customslide($.extend({sliderOpen:true }, options)); 
    }
  }

})( jQuery );

function get_common_ancestor(a, b)
{
    $parentsa = $(a).parents();
    $parentsb = $(b).parents();
    var found = null;
    $parentsa.each(function() {
        var thisa = this;
        $parentsb.each(function() {
            if (thisa == this)
            {
                found = this;
                return false;
            }
        });
        if (found) return false;
    });
    return found;
}

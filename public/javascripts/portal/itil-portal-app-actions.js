 //to load a loading-box
    function loading_box(container_name){
      jQuery(container_name).html("<div class='loading-box' />");
    }

function update_requester_img(input) {
    if (input.files && input.files[0]) 
    {
        var reader = new FileReader();
        reader.onload = function (e) {
               jQuery(".profile_pic img").remove();  
               jQuery(".profile_pic").css("background-image", 'url(' + e.target.result + ')');                    
               jQuery(".profile_pic").addClass("requester-img");  
        }
        reader.readAsDataURL(input.files[0]);
    }
}

function changeCatalogImages(){
    if (Modernizr.mq('only screen and (min-width:0px) and (max-width: 1024px)')) {
          jQuery("[class^='service-catalog-']").each(function(){ 
            var clsName= jQuery(this).attr('class'); 
            if(clsName.indexOf('mobile') == -1)
            {
              var newClsName = clsName.replace('service-catalog-', 'service-catalog-mobile-'); 
              jQuery(this).attr('class', newClsName);    
            }
          });
    }
    else{
      jQuery("[class^='service-catalog-']").each(function(){ 
        var clsName= jQuery(this).attr('class'); 
        if(clsName.indexOf('mobile') != -1)
        {
          var newClsName = clsName.replace('service-catalog-mobile-', 'service-catalog-'); 
          jQuery(this).attr('class', newClsName);    
        }
      });
    }
}

escape_tags = function(element){
    return element.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;')
  }

jQuery(document).ready(function($){
	//Index page
    function adjustWidthForHome(){
        //Width resets for images
        if(jQuery(".quick-link").length != 0){
            jQuery(".announcement-container, .popular-items").addClass('home-reset');
            jQuery('.c-wrapper').css('width', '100%');
        }
    }

    function resizePopularItems(){
        var maxVal = Math.max(jQuery('.popular-services').height(), jQuery('.popular-solutions').height());
        jQuery('.popular-solutions, .popular-services').css('height', maxVal);
    }    

    function adjustNotifyPopup(){
    	//Adjust notification width and position
      	var bodyWidth = jQuery('body').width();
      	jQuery('.notification-popup').width(bodyWidth);
      	jQuery('.notification-popup').css({right:0, left:"auto"});
    }

    //tooltip for ticket attachments
    jQuery(".attachment-tooltip").tooltip(); 

    jQuery('img').each(function(){
      var src = jQuery(this).attr('src');
      if(src && src.indexOf('file:///') != -1){
          jQuery(this).hide();
      }
    });
    if (Modernizr.mq('only screen and (min-width:1024px)')) 
    {
      var change_form = jQuery('#new_itil_change');
      if(change_form.length) {
        initChangeFormSelect2(change_form);
      }
      else {
        jQuery('select').select2({minimumResultsForSearch: 10});
      }
    }
    else{
      jQuery('select').select2('destroy');
    }

    function initChangeFormSelect2(change_form) {
      var eleList = change_form.find("select option[value='']").addClass("dd-placeholder");
      eleList.parent('select').select2({
        minimumResultsForSearch: 10,
        formatSelection: formatBlankOption
      });
    }

    function formatBlankOption(state, optionElm) {
      if (state.id === ""){
        optionElm.addClass('dd-placeholder');
      } else {
        optionElm.removeClass('dd-placeholder');
      }
      return state.text;
    }

    adjustWidthForHome();
    resizePopularItems();

    jQuery(document).on('click', function(e){
    	var container = jQuery('#new-ticket-button i');
    	if (!container.is(e.target)) 
    	{
        	jQuery('.notification-popup').hide();
    	}
    	else
    	{
    		jQuery('.notification-popup').toggle();
    	}
    });

   /* Ticket hover home page */
   if(jQuery("#recent-tickets-list tr").length != 0)
   {
        jQuery('.quick-link-lister li:first-child').mouseover(function(){
            jQuery('#recent-tickets-list').show();
        }).mouseout(function(){
            jQuery('#recent-tickets-list').hide();
        });
   }


    if (Modernizr.mq('only screen and (min-width:721px) and (max-width: 1024px)')) {
        //Announcement handling for ipad
        var len = jQuery('.an-content>div').length;
        if(len >= 2)
        {
          var first_ele = jQuery('.an-content>div:first-child');
          var second_ele  = jQuery('.an-content>div:nth-child(2)');
          var third_ele = jQuery('.an-content>div:last-child');
          var second_ele_clone = second_ele.clone();
          second_ele.remove();
          first_ele.append(second_ele_clone.html());
          jQuery('.an-content>div:first-child i').not(':first').not(':last').remove();
          if(len == 3)
          {
            third_ele.prepend(second_ele_clone.html());                
            jQuery('.an-content>div:last-child i').not(':first').not(':last').remove();
          }
        }
    } 

   if (Modernizr.mq('only screen and (min-width:0px) and (max-width: 1024px)')) {
      //Remove redactors for mobile and ipad
      jQuery('.required_redactor').removeClass('required_redactor').addClass('required');

      //Remove select2 for custom select in export tickets popup
       jQuery("select.custom-select").livequery("select.custom-select", function(){     
        jQuery(this).select2('destroy')
      });

      //Remove select2 for assets dropdown for mobile
      jQuery('#helpdesk_ticket_cmdb_requests_attributes_item_ids').select2('destroy');

      //jPanel
      if(typeof IS_V2_SKINNED_PAGE === "undefined") {
        var jPM = jQuery.jPanelMenu({ keyboardShortcuts:false });
        jPM.on();
      }

      //center tab changes on tab selection
      jQuery('.tab-panel a').each(function(index, item){
        if(jQuery(item).attr('href') == document.location.pathname){
          jQuery('.help-center-tab').text(jQuery(item).text()).attr('href', jQuery(item).attr('href'))
        }
      });

      //Notification popup adjustment for mobile, tablet
      adjustNotifyPopup();

      //Announcement handling for mobiles
       var anlength = jQuery('.an-content>div').length;
       jQuery('.an-content>div').each(function(index, item){ 
        if(index == 0){ 
          jQuery(item).find('i:first').addClass('disabled');
          jQuery(this).show();
        }
        else{
          jQuery(this).hide();
        }
        if(index == anlength -1){
          jQuery(item).find('i:last').addClass('disabled'); 
        }
       });
       jQuery('.an-content>div i:not(".disabled")').each(function(){ 
            if(jQuery(this).hasClass('icon-arrow-left2'))
            {
              jQuery(this).click(function(){
                jQuery(this).parent().hide();
                jQuery(this).parent().prev().show();
              });
            }
            else{
              jQuery(this).click(function(){
                jQuery(this).parent().hide();
                jQuery(this).parent().next().show();
              });
            }
      });

      //Catalog categories display - bug when this code is added from corresponding erb page
      jQuery('.mtitle-head .icon-arrow-down2').click(function(ev){
          jQuery('#m-categories').toggle();
          ev.stopPropagation();
      });
      jQuery(window).resize(function(){
	      adjustNotifyPopup();
      });
   }

   var type_changed = false;
   jQuery(document).on('change', '#helpdesk_ticket_ticket_type', function() {
    if(jQuery("#helpdesk_ticket_ticket_type").val()=="Incident")
      type_changed = true;
    else
      type_changed = false;
   })

    jQuery(document).on('click', '#helpdesk_ticket_submit', function(e) {
      if(jQuery("#helpdesk_ticket_ticket_type").length > 0 && jQuery("#ticket-description").find('div.item-container').length > 0 && type_changed){
        if(!confirm("All the requested items will be deleted when this service request is converted to an incident. Do you wish to proceed?")){
          return false;
        }
      }
     })
    // for delegate header message
    jQuery('.delegate-header').on('ajax:success', function(evt, xhr, status){ 
      jQuery(this).hide();
      post_delete(); 
    });

    //date only field js
    jQuery(document).on('change','.time_removed .date',function(){
      jQuery(this).siblings(".time").val(current_user_time_format['set_midnight']);
    });

    // Tabs
    $(".tabs li").on("click", function(e) {
        var $this = $(this);
        $(".tab-content").removeClass("hide");
        var targetId = $this.find('a').attr('href');
        $(targetId).siblings().hide();
        $this.parent().find('.active').removeClass('active');
        $this.addClass('active');
        $(targetId).show();
    });

    $('.tabs li a').click( function(e) {
        $.scrollTo('.tabs');
    });

    handleEllipsis();

    $(".mark_ticket_closed").on("click",function(e){
      $(this).addClass("disabled");
    })
});// end of jQuery ready fn

 //handle datetime change events for start-end date pairs
function datetime_pair_automation (field_start_date, field_start_time, field_end_date, field_end_time, options) {
  //initialized later to ensure that the pickers are loaded before the values are read from them.
  //used in setMinStart and clearMinStart functions
  var minDate, minTime;
  var stepGap = getOption("step") || 15;
  var clear_start_date_time = getOption("clearStartDateTime") || false;

  function getOption(key) {
    if(options) { 
      return options[key];
    } else {
      return null;
    }
  }

  function resetMinTime(field, time) {
    //maxTime has to be set when minTime is changed
    jQuery(field).timepicker("option", "minTime", time);
    jQuery(field).timepicker("option", "maxTime", "11:45pm");
  }

  function minDateTime() {
    var now = moment();
    var step = stepGap;
    var mins = now.minute();
    var offset = mins % step
    var mins_set = mins - offset + step;
    if (offset >= 2*step/3 && getOption('forceNextStep') == undefined) {
      mins_set += step;
    }
    return now.minute(mins_set).toDate();
  }

  function setMinStartDateTime() {
    try {
      minDate = jQuery(field_start_date).datepicker("getDate");
      minTime = jQuery(field_start_time).timepicker("getTime");
      // set min date and time for pickers
      if(!minDate) {
        //round to the next logical 15th step
        minTime = minDate = minDateTime();
        
        resetMinTime(field_start_time, minTime);
        jQuery(field_start_time).val(moment().format(current_user_time_format['moment']));
        jQuery(field_start_date).datepicker("option", "minDate", minDate);
        jQuery(field_start_date).val(moment().format(getDateFormat("datetime_placeholder")));
      } 
      else {
        //form date string
        var date = minDate.strftime("%Y-%m-%d");
        var time = minTime.strftime(" %H:%M");
        var start_datetime = new Date(date + time);
        // if set datetime is > current time, set current datetime as min
        if(!getOption('dontRoundOff') && (moment().toDate().getTime() < start_datetime.getTime() || getOption('forceNextStep'))) {
          //round to the next logical 15th step
          minTime = minDate = minDateTime();
        }
        resetMinTime(field_start_time, minTime);
        jQuery(field_start_date).datepicker("option", "minDate", minDate);
        clearMinStartTime();
      }
      
    } catch(ex) {
      //do something
    }
  }

  function clearMinStartTime() {
    try {
      if(jQuery(field_start_date).datepicker("getDate").toDateString() == minDate.toDateString()) {
        resetMinTime(field_start_time, minTime);
        if(jQuery(field_start_time).timepicker("getTime").getTime() <= minTime.getTime()) {
          jQuery(field_start_time).timepicker("setTime", minTime);
        }
      }
      else
        resetMinTime(field_start_time, current_user_time_format['set_midnight']);
    } catch(ex) {
      //do something
    }
  }

  function setDates(){
    try {
      //at 11:45 start time, mindate should change to next date. handling using moment 
      time = moment(jQuery(field_start_time).timepicker("getTime"));
      mins = time.minute() + stepGap || 0;
      hrs = time.hour() || 0;
      date = moment(jQuery(field_start_date).datepicker("getDate")).hour(hrs).minute(mins).toDate();
      jQuery(field_end_date).datepicker("option", "minDate", date);
    } catch(ex) {
      //do something
    }
  }

  function setTimes(){
    try {
      if(jQuery(field_end_date).datepicker("getDate") > 
        jQuery(field_start_date).datepicker("getDate"))
        var startTime = current_user_time_format['set_midnight'];
      else
        var startTime = new Date(jQuery(field_start_time).timepicker("getTime").getTime() + stepGap*60000);

      resetMinTime(field_end_time, startTime);
      
      if(jQuery(field_end_date).datepicker("getDate").getTime() == 
        jQuery(field_start_date).datepicker("getDate").getTime())
      {
        if(jQuery(field_start_time).timepicker("getTime").getTime() >= 
          jQuery(field_end_time).timepicker("getTime").getTime())
        {
          jQuery(field_end_time).timepicker("setTime", 
            new Date(jQuery(field_start_time).timepicker("getTime").getTime() + stepGap*60000));
        }
      }
    } catch(ex) {
      //do something
    }
  }

  // if one of the dates if present, initialize the other with min-max values.
  setTimeout(function(){
    if(getOption("minStart")) {
      setMinStartDateTime();
    }
    setDates();
    setTimes();
  },50);

  jQuery(field_start_date).change(function(){
    if(getOption("minStart")) {
      clearMinStartTime();
    }
    setDates();
    setTimes();
  });

  jQuery(field_start_time).change(function(){
    setDates();
    setTimes();
  });

  jQuery(field_end_time).change(function(){
    setTimes();
  });

  jQuery(field_end_date).change(setTimes);

  setTimeout(function(){
      if(clear_start_date_time){
        jQuery(field_start_time).val("").trigger('change');
        jQuery(field_start_date).val("").trigger('change');
      }
    },100);
};
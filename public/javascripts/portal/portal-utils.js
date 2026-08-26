window.PortalUtil = window.PortalUtil || {};

// no conflict check for jQuery
$j = jQuery.noConflict()

// Error handling for console.log
if (typeof console === "undefined" || typeof console.log === "undefined") {
    console = { };
    console.log = function() {
    };
}

function log() {
  var args = Array.prototype.slice.call(arguments);
  if (window.console && window.console.log && window.console.log.apply) {
    console.log(args.join(" "));
  } else {
    // alert(entry);
  }
}

// Image error issues
function imgerror(source){
    if (source.width <= 50) {
      source.src = portal['image_placeholders']['profile_thumb'];
    } else {
      source.src = portal['image_placeholders']['profile_medium'];
    }
    source.onerror = function(){ };
    return true;
}

function default_image_error(source){
  // The various types are attachment | logo | favicon
  var type_class = source.getAttribute('data-type') || "attachment",
      class_name = ['', 'no-image-placeholder', 'no-image-'.concat(type_class) ];
  source.src = portal['image_placeholders']['spacer'];
  source.className += class_name.join(" ");
  // source.onerror = "";

  return true;
}

function deferFocus(element) {
  requestAnimationFrame(function() {
    element.focus();
  });
}

function handleSelectFocus(field) {
  var select2Input = jQuery(field).siblings('.select2-container').find('input');
  if (select2Input.length) {
      deferFocus(select2Input);
      return true;
  }
  return false;
}

function handRedactorFocus(field) {
  var redactorEditor = jQuery(field).siblings('.redactor_editor');
  if (redactorEditor.length) {
      deferFocus(redactorEditor);
      return true;
  }
  return false;
}

// Additional util methods for support helpdesk
// Extending the string protoype to check if the entered string is a valid email or not
String.prototype.isValidEmail = function(){
    return (/^((([a-z]|\d|[!#\$%&'\*\+\-\/=\?\^_`{\|}~]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])+(\.([a-z]|\d|[!#\$%&'\*\+\-\/=\?\^_`{\|}~]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])+)*)|((\x22)((((\x20|\x09)*(\x0d\x0a))?(\x20|\x09)+)?(([\x01-\x08\x0b\x0c\x0e-\x1f\x7f]|\x21|[\x23-\x5b]|[\x5d-\x7e]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(\\([\x01-\x09\x0b\x0c\x0d-\x7f]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF]))))*(((\x20|\x09)*(\x0d\x0a))?(\x20|\x09)+)?(\x22)))@((([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])([a-z]|\d|-|\.|_|~|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])*([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])))\.)+(([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])([a-z]|\d|-|\.|_|~|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])*([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])))\.?$/i).test(this)
}

String.prototype.trim = function(){
    return this.replace(/^\s+|\s+$/g, '')
}

// Mobile checking utility inside javascript
var isMobile = {
    Android: function() {
        return navigator.userAgent.match(/Android/i);
    },
    BlackBerry: function() {
        return navigator.userAgent.match(/BlackBerry/i);
    },
    iOS: function() {
        return navigator.userAgent.match(/iPhone|iPad|iPod/i);
    },
    Opera: function() {
        return navigator.userAgent.match(/Opera Mini/i);
    },
    Windows: function() {
        return navigator.userAgent.match(/IEMobile/i);
    },
    any: function() {
        return (isMobile.Android() || isMobile.BlackBerry() || isMobile.iOS() || isMobile.Opera() || isMobile.Windows());
    }
};

function includesElement(array, element) {
    return array.some(function(item) {
        return item == element;
    });
}

// Layout resize util for portal
function layoutResize(layoutClass1, layoutClass2){
    "use strict"
    var mainbar = $j(layoutClass1).get(0),
        sidebar = $j(layoutClass2)

    // Remove sidebar if empty
    if (!$j.trim(sidebar.html())) sidebar.remove()

    sidebar = $j(layoutClass2).get(0)

    // If no sidebar is present make the main content to stretch to full-width
    if (!sidebar) {
        $j(mainbar).removeClass("main");
        $j(mainbar).css("minHeight","auto");
    }

    // If no mainbar is present make the sidebar content to stretch to full-width
    if (!mainbar) {
        $j(sidebar).removeClass("sidebar");
        $j(sidebar).css("minHeight","auto");
    }


    // Setting equal height for main & sidebar if both are present
    if (mainbar && sidebar) {
        $j(layoutClass1 + ", " + layoutClass2)
            .css("minHeight", Math.max($j(mainbar).outerHeight(true), $j(sidebar).outerHeight(true)))
    }
}

Number.prototype.toTime = function(format) {
  return (new Date())
          .clearTime()
          .addSeconds(this)
          .toString(format || "mm:ss");
}

window.highlight_code = function() {
    jQuery('[rel="highlighter"]').each(function(i,element){
        var brush,
            attr = jQuery(element).attr('code-brush');

        if(attr == 'html'){
            brush = 'js ; html-script: true';
        } else {
            brush = attr;
        }
        jQuery(element).attr('type','syntaxhighlighter').addClass('brush: ' + brush);
    })
    // when doubleclick the code highlighter its giving the text in a single line in IE(11).so this featur is disabled
    if( jQuery.browser.msie && parseInt(jQuery.browser.version, 10) == 11){
        SyntaxHighlighter.defaults['quick-code'] = false;
    }
    SyntaxHighlighter.all();
}

// Delay in typing of search text
var delay = (function(){
  var timer = 0;
  return function(callback, ms){
      clearTimeout (timer);
      timer = setTimeout(callback, ms);
  };
})();

PortalUtil.pageScrollTop = function(duration, animation) {
    setTimeout(function(){ jQuery("html, body").animate({ scrollTop: 0 }, (duration || 250), (animation || 'swing'));  }, 100);
};

var flashTimeOut = 0;
function closeableFlash(flash, timeout){
 flash = jQuery(flash);
 timeout = timeout || 20000;
 jQuery("<a />").addClass("close").attr("href", "#").appendTo(flash).click(function(ev){
    flash.fadeOut(600);
    return false;
 });
 flashTimeOut = setTimeout(function() {
    if(flash.css("display") !== 'none') {
        flash.fadeOut(500);
    }
    clearTimeout(flashTimeOut);
  }, timeout);
}

function uniqueCodeGenerator(name){
    var namearr = name.split('');
    var hash = 0;
    namearr.each(function (char) {
      hash = char.charCodeAt(0) + ((hash << 5) - hash)
    });
    return hash % 4;
}

// Introducing this as alternative to escapeHtml since it does not escape quotation marks    
function sanitizeValue(string) {
  var specialCharacterMap = {
    '&'       : '&amp;',
    '<'       : '&lt;',
    '>'       : '&gt;',
    '"'       : '&quot;',
    "'"       : '&#39;',
    '/'       : '&#x2F;',
    '`'       : '&#x60;',
    '='       : '&#x3D;'
  };
  return String(string).replace(/[&<>"'`=\/]/g, function(key) {
    return specialCharacterMap[key];
  });
}

function escapeHtml(str) {
        var div = document.createElement('div');
        div.appendChild(document.createTextNode(str));
        return div.innerHTML;
};

function unescapeHtml(escapedStr) {
        var div = document.createElement('div');
        div.innerHTML = escapedStr;
        var child = div.childNodes[0];
        return child ? child.nodeValue : '';
};

function getParameterByName(name, url){
  url = url || window.location.href;
  name = name.replace(/[\[]/, "\\\[").replace(/[\]]/, "\\\]");
  var regexS = "[\\?&]" + name + "=([^&#]*)";
  var regex = new RegExp(regexS);
  var results = regex.exec(url);
  if(results == null)
    return "";
  else
    return decodeURIComponent(results[1].replace(/\+/g, " "));
}

function setCookie(name,value,expires_in_days,path){
  var exdate=new Date();
  exdate.setDate(exdate.getDate() + expires_in_days);
  var c_value=escape(value) + ((expires_in_days==null) ? "" : "; expires="+exdate.toUTCString()) + '; path=' + ( (path ==null) ? '/' : path);
  document.cookie=name + "=" + c_value;
}

function getCookie(name){
  var i,x,y,ARRcookies=document.cookie.split(";");
  for (i=0;i<ARRcookies.length;i++)
  {
    x=ARRcookies[i].substr(0,ARRcookies[i].indexOf("="));
    y=ARRcookies[i].substr(ARRcookies[i].indexOf("=")+1);
    x=x.replace(/^\s+|\s+$/g,"");
    if (x==name)
    {
      return unescape(y);
    }
  }
}

function deleteCookie(name, path){
  setCookie(name,'',-1,path);
}

escape_tags = function(element){
    return element.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;')
}

/*  For making the hash link content at the top when the target content is at the bottom of the page
  
  Procedure:
  ----------

      1. Calculates the current position of the target content
      2. Calculate the Padding as the distance / gap between the target position in window from top
      3. Add the calculated padding to the view container's bottom
      4. Scroll to the target content
*/
function highlightHashLink(viewContainer, url) {

    $j(viewContainer).css("padding-bottom","20px");

    var targetContent = $j('#'+ url);

    if(targetContent.get(0)!=undefined) {
        window.scrollTo(0, targetContent.offset().top);
        var targetWindowPosition = targetContent[0].getBoundingClientRect().top;  // Gets the current position from in the window (Not in the whole document, only in the window which we / user can see)

        if(targetWindowPosition > 5) {
            $j(viewContainer).css("padding-bottom", targetWindowPosition + "px");
            if($j(".sidebar").get(0)!=undefined)
              layoutResize(".content.single-article-main",".sidebar");
            window.scrollTo(0, targetContent.offset().top);
        }
        // Fix for - Related Articles are removed after the page is aligned, making the content go up 
        else if(targetWindowPosition < 0) {
             window.scrollTo(0, targetContent.offset().top);
        }
    }
    window.location.hash = "#"+url;

}

/**
 * Wraps ellipsis for the overflowing text automatically, displaying full text in the twipsy tooltip
 * (ported from ItilUtils.js)
 * @param element_id
 */

function handleEllipsis(element_id){
    var isEllipsisActive =  function(e){ return e.offsetWidth < e.scrollWidth; };
    var elements = element_id ? jQuery(element_id).find("[data-ellipsis=true]") : jQuery("[data-ellipsis=true]");
    elements.each(function() {
        if(jQuery(this).is(':visible')) {
            var ele = jQuery(this)[0];
            var title = jQuery(ele).text();
            if(!jQuery(ele).attr("title"))
                jQuery(ele).attr("title", title);
            if(!isEllipsisActive(ele)){
                jQuery(ele).removeAttr('title');
                jQuery(ele).css('overflow','visible');
            }
            else{
                jQuery(ele).twipsy();
            }
        }
    });
}

// Count handler for mini paragraphs
$j(document).ready(function() {
  // adding under ready as uderscore(_) is loaded after portal-util
  $j(document).on('keyup change', '.para-mini', _.debounce(function(event) {
    var target = $j(event.target);
  
    target.parents('.mini-para-controls').find('.current-count').text(target.val().length);
  }, 300));
});

// ported from utils.js
jQuery.scrollTo = function(element, options) {
    var defaults = { speed: 500,  offset: jQuery('#sticky_header').outerHeight(true) };
    var opts = jQuery.extend({}, defaults, options || {});
    var el = jQuery(element);
    el.length > 0 && jQuery('body, html').animate({ scrollTop: el.offset().top - opts.offset }, opts.speed);
};

PortalUtil.isNonDesktopViewPort = function() {
    return !!(typeof Modernizr !== 'undefined' && Modernizr.mq('only screen and (min-width:0px) and (max-width: 1024px)'))
};

PortalUtil.isRTL = (jQuery('html').attr('dir') === "rtl");

/**
 * Restricting Character Limit for a input field 
 * @param form - jQuery DOM Selector of the Form
 * @param options - JSON Object
 *   maxlength - maxlength to be allowed. [Default:255]
 *   warningMsgIndexLength - Character Limit for displaying the Warning Message [Default:253]
 *   textBoxSelector - input fields selector [Default:input[type='text']]
 *   events - array of Events representing when to fire. [Default:[keydown,change]]    
 */

function restrictCharLimitTextBox(form, options) {
    var defaultOptions = {
        maxlength: 255,
        warningMsgIndexLength: 253,
        textBoxSelector: "input[type='text']:not(.multi_lookup)",
        events: ['keydown', 'change', 'blur'],
    };

    var currOptions = jQuery.extend({}, defaultOptions, options);
    jQuery(form).find(currOptions.textBoxSelector).attr('maxlength', currOptions.maxlength).on(currOptions.events.join(' '), function (e) {
        if (this.value.length >= currOptions.warningMsgIndexLength) {
            var validateEle = jQuery(form).validate();
            var errors = {};
            errors[this.name] = errors[this.name] = I18n.t('portal.validator.character_limit', {count: currOptions.maxlength});
            validateEle.showErrors(errors);
        }
    });
}

function handleLookUpAutoComplete(domSelectorLookup) {
    lookupOption = function (entity) {
        return "<div class='select2-result-lookup clearfix'>" + "<span class='select2-result-agent-meta'></span>" + "<span class='option-lookup-email'>" +  escape_tags(entity.value || entity.text)  + "</span></div>";
    }
    lookupOptionResult= function (entity) {
      //Below change is for showing Asset Tag and Serial Number in Asset Lookup Fields
      if(entity.asset_tag || entity.serial_number){
        return "<div class='select2-result-lookup clearfix'>" + "<span class='select2-result-agent-meta'></span>" + "<span class='option-lookup-email'>" +  escape_tags(entity.value || entity.text)  + "</span> <div><span class=''>"+I18n.t('js_translations.cmdb.asset_tag')+"</span>: <span class='option-lookup-email'>" +  escape_tags(entity.asset_tag || '-')  +"</span> <span class=''>"+I18n.t('js_translations.cmdb.serial_number')+"</span>: <span class='option-lookup-email'>" +  escape_tags(entity.serial_number || '-')  +"</span> </div></div>";
      }else{        
        return "<div class='select2-result-lookup clearfix'>" + "<span class='select2-result-agent-meta'></span>" + "<span class='option-lookup-email'>" +  escape_tags(entity.value || entity.text)  + "</span></div>";
      }
    }
    var lookupAutoCompleteUrl = '/lookup_choices';
    var elem = jQuery(domSelectorLookup);
    var placeholder = "...", multiple = false;
    if(elem.hasClass("multiple")) {
      placeholder = "";
      multiple = true;
    }

    function fieldsValuesForCondition(item_id) {
        var fieldValueHash = {},
            fields = jQuery("[data-field-name *= '" + item_id + "~']:not([type=hidden])"),
            fieldName;

        fields.each(
            function () {
                fieldName = jQuery(this).attr('data-field-name').split('~').last();
                fieldValueHash[fieldName] = jQuery(this).val();
            }
        );

        return fieldValueHash;
	};

    elem.each(function(index, element) {
        var elementRef = jQuery(element);
        var minInput = 2;
        if(elementRef.attr('data_bo_lookup') === 'true'){
          minInput = 0;
        }
        if(D42Util.INVENTORY_DATA_SOURCES.includes(elementRef.attr('data-data-source'))) {

          var d42SourceUrlResources = D42Util.SOURCE_TO_URL;

          lookupAutoCompleteUrl = '/api/_/itam/<resource_name>/autocomplete';
          lookupAutoCompleteUrl = lookupAutoCompleteUrl.replace('<resource_name>', d42SourceUrlResources[elementRef.attr('data-data-source')]);
        }
        elementRef.select2({
            dropdownCssClass: 'lookup-search',
            containerCssClass: 'lookup-search-container',
            minimumInputLength: minInput,
            ajax: {
                url: lookupAutoCompleteUrl,
                dataType: 'json',
                data: function (params) {
                    var dataSource = this.attr('data-data-source');

                    if(D42Util.INVENTORY_DATA_SOURCES.includes(dataSource)) {
                      var conditions = {};
                      try {
                        conditions = JSON.parse(this.attr('data-field-condition')).requester;
                      } catch(err) {
                        console.error(err);
                      }
                      return {
                        advanced: D42Util.buildD42Query(params, dataSource, conditions)
                      }
                    }

                    return {
                        q: params, // search term
                        field_name: this.attr('data_field_name'),
                        item_id: this.attr('data_object_id'),
                        module: 'service_catalog',
                        field_hash: fieldsValuesForCondition(this.attr('data_object_id'))
                    };
                },
                results: function (data, params) {
                    var filteredData = data.results;
                    if(!_.isEmpty(window.serviceRequestBRFormValidator)) {
                        var fieldIdAndName = elementRef.attr("data-field-name");
                        var itemId = fieldIdAndName.split("~")[0];
                        var fieldName = fieldIdAndName.split("~")[1];
                        filteredData = window.serviceRequestBRFormValidator.applyPopulateRemoveOnAjaxResponse(itemId, fieldName, data.results);
                    }
                    return {
                        results: filteredData
                    };
                }
            },
            placeholder: placeholder,
            multiple: multiple,
            allowClear: true,
            closeOnSelect: true,
            triggerChange: true,

            escapeMarkup: function (markup) {
                return markup;
            },
            minimumInputLength: minInput,
            formatSelection: lookupOption,
            formatResult: lookupOptionResult,
        });
    });
}
window.PortalUtil.SR_dynamicSectionChangeHandler = function(autopopulateSectionField) {
    var $inputLookupAutocomplete = jQuery("input.lookup-autocomplete");
    var $inputMultiLookupAutocomplete = jQuery("input.lookup-autocomplete-multiple");
    $inputLookupAutocomplete.length && handleLookUpAutoComplete($inputLookupAutocomplete);
    $inputMultiLookupAutocomplete.length && handleLookUpAutoComplete($inputMultiLookupAutocomplete);
    jQuery(document).on("change",".dynamic_section", function(e){
        var selected = jQuery(this).val();
        selected = selected.replace(/\s/g, '_');
        var selector = '#catalog_section'+jQuery(this).attr("id").split("requested_item_value_attributes")[1]+'_'+(selected.replace(/[!"#$%&'()*+,\\./:;<=>?@[\]^`{|}~]/g, '\\$&'));
        var section = jQuery(this).parent().next();
        if(section.hasClass('catalog_section')){
        section.remove();
        }
        var element = jQuery(this).parents(".custom-fields").find(selector);
        if(element.length != 0) {
          jQuery(element.val()
                .replace(new RegExp('&lt;/textarea&gt;', 'g'), '</textarea>')
                .replace(new RegExp('&lt;', 'g'), '&#60;')
                .replace(new RegExp('&gt;', 'g'), '&#62;'))
              .insertAfter(jQuery("#"+this.id).parents('li.field'));
    
        if(jQuery('.catalog_section').find('select').length){
            jQuery('.catalog_section').find('select').select2({minimumResultsForSearch: 10});
        }
        }
        var field_name = jQuery(this).parent().next().data('parent-section');
        handleLookUpAutoComplete(jQuery(".catalog_section[data-parent-section='" + field_name + "'] input.lookup-autocomplete"));
        handleLookUpAutoComplete(jQuery(".catalog_section[data-parent-section='" + field_name + "'] input.lookup-autocomplete-multiple"));
        if(!_.isEmpty(window.serviceRequestBRFormValidator)) {
          var brFieldName = jQuery(this).attr("data-field-name");
          if (brFieldName) jQuery(document).trigger("SECTION_TRIGGER_SR_BUSINESS_RULES", [brFieldName]);
        }
        if(autopopulateSectionField && !jQuery(this).parents('#additional-items-section').length) {
          jQuery(document).trigger('dynamicSectionAutopopulate')
        }
	});
};

// Start date cannot be blank when end is present
PortalUtil.datetime_pair_validation = function(field_start_date, field_start_time, field_end_date, field_end_time, options) {
    var form = jQuery(field_start_date).closest("form");
    jQuery(form).submit(function(event){
        if(jQuery(field_end_date).val() && jQuery(field_end_time).val()) {
            if(!(jQuery(field_start_date).val() && jQuery(field_start_time).val())) {
                var error_element = jQuery(field_start_date).parents("li").find(".error");
                if(error_element.hasClass('hide'))
                    error_element.removeClass('hide').html(options.error_msg[0]);
                else
                    error_element.html(options.error_msg[0]);

                if(options.button_id) {
                    jQuery(options.button_id).button('reset');
                }

                event.stopImmediatePropagation();
                return false;
            }
        }
    });
};

//handle datetime change events for start-end date pairs
PortalUtil.datetime_pair_automation = function(field_start_date, field_start_time, field_end_date, field_end_time, options) {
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
      var timeField = jQuery(field);
      timeField.timepicker("option", "minTime", time);
      // don't set max time if it's custom time input field
      if (!timeField.hasClass("time_input")) timeField.timepicker("option", "maxTime", "11:45pm");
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

PortalUtil.setViewMoreWithAutoHeight = function(targetElement, options){
  jQuery(targetElement).readmore({
      collapsedHeight: options.collapsedHeight || 50,
      afterToggle: function(trigger, element, expanded){
        /* If item description given as table with logo or text with image, expanded height calculated by readmore.js was not correct as the content was still getting hidden. So, calculating the height here during expand to view full content. */
        if(expanded) {
          jQuery(element).css('height', 'auto');
          var elementComputedHeight = window.getComputedStyle(element[0], null).getPropertyValue('height');
          var getHeightValueFromString = elementComputedHeight.replace(/[^-\d\.]/g, '');
          var elementHeightToNumber = parseInt(getHeightValueFromString, 10);
          jQuery(element).css({'height': elementHeightToNumber});
        }
      } 
  });
}

PortalUtil.profileImageUrl = function(actor_id) {
  return API_V2_PATH+'/users/'+actor_id+'/profile_image_no_blank?hashval='+fsCryptoJS.MD5('actor_id:'+actor_id).toString();
}

PortalUtil.createPaginatedDropdownField = function() {
  window.cachedPicklist = window.cachedPicklist || {};
  jQuery(".input-select2-paginate").livequery(function(){
    var _this = jQuery(this);
    if(_this.data("pagination")){
      _this.select2({
        allowClear: true,
        minimumResultsForSearch: 10,
        initSelection: function(ele,cb){
          var defaultValue = ele.data("default-value");
          if(defaultValue){
            var id = ele.data("default-id") || defaultValue;
            ele.select2("data",{id: id, text: defaultValue});
            ele.data("default-value","").data("default-id","");
          } else {
            cb({id: ele.val() || "", text: ele.val() || "..."});
          }
        },
        query: function(query){
          var url = _this.data("remote-url");
          var params = {
            page: query.page || 1,
            search_params: query.term || ""
          }
          if(_this.data("loading") && params.page != 1){ //To prevent duplicate server calls while the data is loading
            return false;
          }
          var paramStr = jQuery.param(params);
          if(window.cachedPicklist[url+paramStr] && query.page==1 && !query.term){
            query.callback(window.cachedPicklist[url+paramStr])
          } else {
            _this.data("loading", true);
            jQuery.ajax({
              url: url,
              dataType: 'json',
              data: params,
              success: function (data) {
                var response = {
                  results: jQuery.map(data.results, function (item) {
                    var id = item.id || item.name || "";
                    return { id: id, text: item.name || "..." };
                  }),
                  more: data.more
                }
                if(query.page==1 && !query.term) {
                  window.cachedPicklist[url+paramStr] = response;
                }
                query.callback(response);
              },
              complete: function() {
                _this.data("loading", false);
              }
            });
          }
        }
      });
    }
  });
}

PortalUtil.wsDropdownOptions = function(option) {
  if (!option.id) return jQuery("<div>").text("...");

  var optionElement = jQuery(option.element);
  var wsData = optionElement.data();
  var logoData = {
    workspace_logo: wsData.logoPresent ? wsData.logoUrl : null,
    name: option.text,
    preferences: {
        logo_id: wsData.logoId,
        logo_icon: wsData.logoIcon
    },
    logo_cls: 'small-drop'
  };

  if(typeof PARTIALS !== 'undefined') return PARTIALS['workspace_logo'](logoData);
  return HBSUtils.getPartials("workspace")["_logo"](logoData);
}

PortalUtil.redefineWsSelect2 = function(element_selector, formatSelectionCallback) {
  var callback = formatSelectionCallback || PortalUtil.wsDropdownOptions;
  var wsElement = jQuery(element_selector);

  if (wsElement.data("select2")) wsElement.select2("destroy");

  wsElement.select2(
    {
      formatResult: PortalUtil.wsDropdownOptions,
      formatSelection: callback,
      minimumResultsForSearch: -1
    }
  );
}

// This will replace prefix text of WS logo with image, once loaded
PortalUtil.onWsLogoLoaded = function(elm){
  jQuery(elm).removeClass('invisible')
            .closest('.ws-icon').addClass('ws-image').removeClass('ws-logo ws-logo-loader')
            .find('.logo-name').remove();
}

PortalUtil.loadWsGroupForPortal = function (module, element) {
    var formId = jQuery(element).closest("form").attr("id"),
        groupEl = (formId === "new_helpdesk_ticket" || formId === "cb-ticket-fields-form") ? jQuery("#helpdesk_ticket_group_id") : jQuery("#itil_change_group_id");

    if(!groupEl.get(0)) return;

    var workspaceId = jQuery(element).val(),
        groupValue = groupEl.val(),
        url = "/helpdesk/commons/workspace_groups/"+ (workspaceId || 1) +"?portal=true";

    if(groupValue){
        url = url + "&group=" + groupValue;
    }
    groupEl.html("<option value=''>...</option>");
    jQuery.get(url, function(data){
        groupEl.html(data);
        groupEl.select2("val", groupValue ? groupValue : "none");
        groupEl.trigger("change");
    });
}

PortalUtil.addArchivalBadge = function (container) {
  var archivalBadge = '<span class="archived-badge" role="note">' + I18n.t("js_translations.portal.archived") + '</span>';
  container.append(archivalBadge);
}

// This will remove image loader background when there is an error in fetching image
PortalUtil.onWsLogoError = function(elm) {
  jQuery(elm).closest('.ws-icon').removeClass('ws-logo-loader');
}

PortalUtil.escapeQuotes = function (str) {
  return str ? str
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;') : str;
}

PortalUtil.consumeDayPass = function (url) {
  url = url || '/a/dashboard';
  return jQuery.ajax({
    url: '/support/view_agent_portal',
    method: 'GET',
  }).done(function(response){
    if(response.success) {
      window.open(url, '_self');
    }
  }).fail(function(err) {
    if(err.status == 403) {
      setTimeout(() => {
        PortalUtil.initNoDayPassModal();
      })
    } else {
      jQuery("#noticeajax").text(I18n.t('js_translations.something_went_wrong_msg')).show();
      if(typeof(closeableFlash) != "undefined"){
        closeableFlash("#noticeajax",5000);
      }
    }
    console.log(err);
  })
}

PortalUtil.showConsumeDayPassModal = function (url) {
  var dayPassConsumptionModal = jQuery('#open-daypass-consumption-modal');
  dayPassConsumptionModal.trigger('click');
  jQuery('#daypass-modal-content-submit').off('click').on('click', function() {
    var consumeDayPassAjax = PortalUtil.consumeDayPass(url);
    consumeDayPassAjax.always(() => {
      jQuery('#daypass-modal-content-cancel').trigger('click');
    });
  })
}

PortalUtil.initNoDayPassModal = function () {
  var noDayPassModal = jQuery('#open-no-daypass-modal');
  noDayPassModal.trigger('click');
}

/**
 * we are adding a safe fallback value, if the lastModified is negative
 * REF - FS-250779
 * @param {number} lastModified
 * @returns {number} - Returns the last modified time of the file.
 */
PortalUtil.getLastFileModifiedTime = function(lastModified) {
    if (lastModified > 0) {
        return parseInt(lastModified, 10) / 1000;
    }
    return Date.now() / 1000;
}

PortalUtil.addAriaDescribedByForSelect = function(selectFields){
  /** 
    * Select2FocusField has dedicated label field which is overriden by aria-labelledby.
    * This method moves the `aria-labelledby` value to `aria-describedby` to ensure both the label 
    * and additional descriptions are announced.
    * Using setTimeout as this can be updated when the main thread is free
  */
 if(!selectFields || !selectFields.length) return;
 setTimeout(function(){
    selectFields.each(function(index, field){
      var select2FocusField = field.parentElement.querySelector('.select2-container input.select2-focusser');
      if(select2FocusField){
          var describedById = select2FocusField.getAttribute('aria-labelledby');
          select2FocusField.removeAttribute('aria-labelledby');
          select2FocusField.setAttribute('aria-describedby', describedById);
      }
    })
  }, 0)
}

PortalUtil.focusInvalidField = function(validator){
  if (!validator.errorList.length) return;

  var invalidField = validator.errorList[0].element;
  var fieldType = invalidField.tagName;

  var focusHandlers = {
      SELECT: handleSelectFocus,
      TEXTAREA: handRedactorFocus
  };

  var handled = focusHandlers[fieldType] && focusHandlers[fieldType](invalidField);

  if(!handled){
    validator.focusInvalid(); // Default behavior
  }
}

PortalUtil.initStringReplaceFix = function(){
  if (window.Prototype) {
    this.stringReplaceFix = String.prototype.replace;
  }
};

PortalUtil.applyStringReplaceFix = function(){
  this.cached_replace_method = String.prototype.replace;
  String.prototype.replace = this.stringReplaceFix;
};

PortalUtil.resetStringReplaceFix = function(){
  String.prototype.replace = this.cached_replace_method;
  this.cached_replace_method = null;
};

/**
 * Loads Device42 CMDB associations and displays them in the specified container
 * @param {Array} associations - Array of objects with {id, item_type} properties
 * @param {string} targetSelector - jQuery selector for the container element (e.g., '#d42_asset_list')
 * @param {string} itemClass - Optional CSS class for each item div (default: '')
 */
PortalUtil.loadDevice42Associations = function(associations, targetSelector, itemClass) {
  if(!associations.length) return;
  var entityMap = {
    1: {
      key: 'assets',
      values: []
    },
    2: {
      key: 'businessapps',
      values: []
    },
    3: {
      key: 'devices',
      values: []
    },
    4: {
      key: 'resources',
      values: []
    }
  };

  associations.forEach(function(item) {
    if (entityMap[item.item_type]) {
      entityMap[item.item_type].values.push(item.id);
    }
  });

  var url = '/api/channel/itam/config-items';
  var params = new URLSearchParams();
  Object.values(entityMap).forEach(function(entityVal) {
    if(entityVal.values.length) {
      params.append(entityVal.key, entityVal.values.join(','));
    }
  });

  if(params.toString()) {
    url += '?' + params.toString();
  }

  jQuery.ajax({
    type: "get",
    url: url,
    success: function(response) {
      var items = '';
      var itemClassAttr = itemClass ? ' class="' + itemClass + '"' : '';

      Object.entries(response).forEach(function(entry) {
        var key = entry[0];
        var records = entry[1];
        if(key !== 'errors') {
          records.forEach(function(record) {
            items += '<div' + itemClassAttr + '>' + record.name + '</div>';
          });
        }
      });

      jQuery(targetSelector).append(items);
    }
  });
};

if (typeof PortalUtil !== 'undefined' && PortalUtil.initStringReplaceFix) {
  PortalUtil.initStringReplaceFix();
}

/*
 * @author venom
 */
window.Helpdesk = window.Helpdesk || {};
(function ($) {
  Helpdesk.settings = {}   
}(window.jQuery));

var $J = jQuery.noConflict();
is_touch_device = function() {
  return !!('ontouchstart' in window) // works on most browsers
      || !!('onmsgesturechange' in window); // works on ie10
};
window.xhrPool = [];

function BRPopulateUtil(brExecutor, fieldName){
  this.brExecutor = brExecutor;
  this.fieldName = fieldName;
  var isNull = function(item){
    return (typeof (item) == "undefined" || item == null);
  };
  var isEmpty = function(obj){
    return (isNull(obj) || Object.keys(obj).length == 0)
  };
  var isNestedChild = function(brExecutor, fieldName){
    if(!_.isEmpty(brExecutor) && !_.isEmpty(brExecutor.fieldStates) && !_.isEmpty(brExecutor.fieldStates[fieldName])){
      return brExecutor.fieldStates[fieldName]["field_type"] == "nested_child";
    }
    return false;
  };
  var hasFieldStates = function(brExecutor, fieldName){
    if (_.isEmpty(brExecutor) || _.isEmpty(brExecutor.fieldStates) || _.isEmpty(brExecutor.fieldStates[fieldName])){
      return false;
    }
    return true;
  }
  var hasPopulateChoices = function(brExecutor, fieldName, actionType){
    var flag =  !_.isEmpty(brExecutor.fieldStates[fieldName][actionType]);
    if (!flag && isNestedChild(brExecutor, fieldName)){
      var parentFieldName = brExecutor.fieldStates[fieldName]["parent_field"];
      if (isNull(parentFieldName)){
        return flag;
      } else {
        flag = flag || hasPopulateChoices(brExecutor, parentFieldName, actionType);
      }
    }
    return flag;
  };

  this.isEnabled = hasFieldStates(this.brExecutor, this.fieldName) && (hasPopulateChoices(this.brExecutor, this.fieldName, "populate") || hasPopulateChoices(this.brExecutor, this.fieldName, "remove"));

  this.init = function(){
    if(this.isEnabled){
      this.poulateEnabled = hasPopulateChoices(this.brExecutor, fieldName, "populate");
      this.removeEnabled = hasPopulateChoices(this.brExecutor, fieldName, "remove");
      this.populateOptionsList = this.brExecutor.fieldStates[fieldName]["populate"] || [];
      this.removeOptionsList = this.brExecutor.fieldStates[fieldName]["remove"] || [];
    }
  };
  this.init();
  this.isValidChoice = function(item, id){
    if (id != ""){
      var dispId = item.display_id || item.id;
      if (this.poulateEnabled && !_.include(this.populateOptionsList, dispId)){
        return false;
      } else if (this.removeEnabled && _.include(this.removeOptionsList, dispId)){
        return false;
      }
    }
    return true;
  }
}

(function($){
    // IE 11
    if (!!navigator.userAgent.match(/^(?=.*\bTrident\b)(?=.*\brv\b).*$/)){
      $.browser = { msie: true, version: "11" };
      $('html').addClass('ie ie11');
    }
   // Global Jquery Plugin initialisation
   // $.fn.qtip.baseIndex = 10000;

  // App initialisation
  $.oldajax = $.ajax;
  $.xhrPool_Abort  = function(){
    if(window.xhrPool)
    {
      for (var i = 0; i < window.xhrPool.length; i++) {
        window.xhrPool[i].abort();
      }
      window.xhrPool = [];
    }
  }
  $.ajax = function(options)
  {
    if(options.persist)
    {
      return $.oldajax(options);
    }
    else
    {
      var original_complete = options.complete || function(){};
      options.complete = function(xhr,status)
      {
        var index = window.xhrPool.indexOf(xhr)
        if(index> -1)
        {
          window.xhrPool.splice(index,1);
        }
        original_complete(xhr,status);
      }
      var xhr = $.oldajax(options);
      if (xhr) window.xhrPool.push(xhr);
      return xhr;
    }

  }
  $(document).ready(function() {
    var widgetPopup = null;
    var hoverPopup =  false;
    var hidePopoverTimer;
    var insideCalendar = false;
    var closeCalendar = false;

    if (is_touch_device()) {
      $('html').addClass('touch');
    }

    //IE10
    if ($.browser.msie && parseInt($.browser.version) == 10) {
      $('html').addClass('ie ie10');
    }

    $("body").click(function(ev){
      hideWidgetPopup(ev);
    });

    $("a.dialog2, a[data-ajax-dialog], button.dialog2").livequery("a.dialog2, a[data-ajax-dialog], button.dialog2", function(ev){
      $(this).dialog2();
    })
    
    //Added for social tweet links
    $(".autolink").livequery(".autolink", function(ev){
      $(this).autoLink();
    })
    

    //Stickey Header and Button collapsed
    window.sticky = new SetupSticky();

    $('.menuselector').livequery('.menuselector', function(){$(this).menuSelector() })

    hideWidgetPopup = function(ev) {
      if((widgetPopup != null) && !$(ev.target).parents().hasClass("popover")){
        if(!insideCalendar)
        {
          widgetPopup.popover('hide');
          widgetPopup = null;
        }
      }
      if (closeCalendar)
      {
        insideCalendar = false;
        closeCalendar = false;
      }
    }

    hidePopover = function (ev) {
      if(!$.contains(this, ev.relatedTarget) ) {
        if(hoverPopup && !$(ev.relatedTarget).is('[rel=contact-hover]')) {
          hidePopoverTimer = setTimeout(function() {widgetPopup.popover('hide'); hoverPopup = false;},1000);
        }
        if(!$(ev.relatedTarget).is('[rel=more-agents-hover]')) {
          hidePopoverTimer = setTimeout(function() {$('.hover-card-agent').parent().remove(); },500);
        }
      }
    };

    hideActivePopovers = function (ev) {
      $('[rel=widget-popover],[rel=contact-hover],[rel=hover-popover],[rel=more-agents-hover]').each(function(){
        if (ev.target != $(this).get(0))
          $(this).popover('hide');

        //Not hiding the popup if the current event is actually trying to trigger the same popup
        //That would result in Hiding the popover and immediately showing it again.
      });
    };

    $(document).on('mouseleave', 'div.popover', hidePopover).on('mouseenter','div.popover', function (ev) {
      clearTimeout(hidePopoverTimer);
    });

    $("a[rel=popover]")
      .popover({
        delayOut: 300,
        trigger: 'manual',
        offset: 5,
        html: true,
        reloadContent: false,
        template: '<div class="arrow"></div><div class="inner"><div class="content"><div></div></div></div>',
        content: function(){
          return $("#" + $(this).attr("data-widget-container")).html();
        }
      });

    $("a[rel=click-popover-below-left]").livequery("a[rel=click-popover-below-left]", function(){
      $(this).popover({
        delayOut: 300,
        trigger: 'manual',
        offset: 5,
        html: true,
        reloadContent: false,
        placement: 'belowLeft',
        template: '<div class="dbl_up arrow"></div><div class="hover_card inner"><div class="content ' + $("#" + $(this).attr("data-widget-container")).data('container-class') + '"><div></div></div></div>',
        content: function(){
          return $("#" + $(this).attr("data-widget-container")).html();
        }
      });
    });

    $("a[rel=widget-popover]")
      .popover({
        delayOut: 300,
        trigger: 'manual',
        offset: 5,
        html: true,
        reloadContent: false,
        template: '<div class="arrow"></div><div class="inner"><div class="content"><div></div></div></div>',
        content: function(){
          return $("#" + $(this).attr("data-widget-container")).val();
        }
      });
    $("[rel=more-agents-hover]").livequery("[rel=more-agents-hover]", function(){
      if(typeof agentCollisionData != 'undefined')
        {
          $(this).popover({
            delayOut: 300,
            trigger: 'manual',
            offset: 5,
            html: true,
            reloadContent: false,
            template: '<div class="dbl_left arrow"></div><div class="hover_card hover-card-agent inner"><div class="content"><div></div></div></div>',
            content: function(){
                var container_id = "agent-info-div";
                var agentContent = '<ul id='+container_id+' class="fc-agent-info">';
                agentCollisionData.forEach(function(data){
                    agentContent += '<li class ="agent_name" id="'+data.userId+'"> <strong>'+data.name+'</strong></li>';
                });
                return agentContent+'</ul>';
            }
          });
        }
    });

    $("[rel=contact-hover]").livequery("[rel=contact-hover]", function(){
      $(this).popover({
        delayOut: 300,
        trigger: 'manual',
        offset: 5,
        html: true,
        reloadContent: false,
        template: '<div class="dbl_left arrow"></div><div class="hover_card inner"><div class="content"><div></div></div></div>',
        content: function(){
          var container_id = "user-info-div-"+$(this).data('contactId');
          return jQuery("#"+container_id).html() || "<div class='sloading loading-small loading-block' id='"+container_id+"' rel='remote-load' data-url='"+$(this).data('contactUrl')+"'></div>";
        }
      });
    });

    $("a[rel=hover-popover-below-left]").livequery("a[rel=hover-popover-below-left]", function(){
      $(this).popover({ 
        delayOut: 300,
        offset: 5,
        trigger: 'manual',
        html: true,
        reloadContent: false,
        placement: 'belowLeft',
        template: '<div class="dbl_up arrow"></div><div class="hover_card inner"><div class="content ' + $("#" + $(this).attr("data-widget-container")).data('container-class') + '"><p></p></div></div>',
        content: function(){
          return $("#" + $(this).attr("data-widget-container")).val();
        }
      });
    });

    $("[rel=hover-popover]").livequery("[rel=hover-popover]", function(){
       $(this).popover({
         delayOut: 300,
         trigger: 'manual',
         offset: 5,
         html: true,
         reloadContent: false,
         template: '<div class="dbl_left arrow"></div><div class="hover_card inner"><div class="content"><div></div></div></div>',
         content: function(){
           return $(this).data("content") || $("#" + $(this).attr("data-widget-container")).val();
         }
        });
      });

    $("textarea.autosize").livequery("textarea.autosize", function(){
      $(this).autosize();
    });

    $("[rel=remote-load]").livequery("[rel=remote-load]", function(){
      if(!document.getElementById('remote_loaded_dom_elements'))
        $("<div id='remote_loaded_dom_elements' class='hide' />").appendTo("body");

      var $this = jQuery(this)

      $(this)
        .load($(this).data("url"), function(){
          $(this).attr("rel", "");
          $(this).removeClass("sloading loading-small loading-block");

          if(!$this.data("loadUnique"))
            $(this).clone().prependTo('#remote_loaded_dom_elements');

          if($this.data("extraLoadingClasses"))
            $(this).removeClass($this.data("extraLoadingClasses"));
        });
    });

    // Uses the date format specified in the data attribute [date-format], else the default one 'yy-mm-dd'
    $("input.datepicker_popover").livequery("input.datepicker_popover", function() {
      var dateFormat = 'yy-mm-dd';
      if($(this).data('date-format')) {
        dateFormat = $(this).data('date-format');
      }
      var calendarOptions = {
        dateFormat: dateFormat,
        beforeShow: function(){
          insideCalendar=true;
          closeCalendar=false;
        },
        onClose: function(){
          closeCalendar=true;
        }
      };
      if(!$(this).hasClass("itil_default_date")){
        calendarOptions.yearRange = "1900:+10";
        calendarOptions.afterShow = function(ele, inst) {
          $(inst.dpDiv).find("select.ui-datepicker-month, select.ui-datepicker-year").select2({
            formatNoMatches: function() {
              return I18n.t('js_translations.select2.no_matches');
            }
          });
        };
      }
      $(this).datepicker(calendarOptions);
      if($(this).data('showImage')) {
        $(this).datepicker('option', 'showOn', "both" );
        $(this).datepicker('option', 'buttonText', "<i class='ficon-date'></i>" );
      }
    });

    // Configure date picker day names based on UI mode
    if (typeof $.datepicker !== 'undefined') {
      // Set day names based on UI mode
      var dayNamesMin = window.mode === 'modern-ui' 
        ? ['S','M','T','W','T','F','S']  // 1 letter for modern UI
        : ['Su','Mo','Tu','We','Th','Fr','Sa'];  // 2 letters for classic UI
      
      // Update the default regional settings
      $.datepicker.regional[''].dayNamesMin = dayNamesMin;
      $.datepicker.setDefaults($.datepicker.regional['']);
    }

    // Configure daterangepicker day names based on UI mode
    if (typeof $.fn.bootstrapDaterangepicker !== 'undefined') {
      // Set day names based on UI mode
      var daysOfWeek = window.mode === 'modern-ui' 
        ? ['S','M','T','W','T','F','S']  // 1 letter for modern UI
        : ['Su','Mo','Tu','We','Th','Fr','Sa'];  // 2 letters for classic UI
      
      // Override the daterangepicker method to automatically include day names
      var originalDaterangepicker = $.fn.bootstrapDaterangepicker;
      $.fn.bootstrapDaterangepicker = function(options) {
        // Ensure options and locale exist
        options = options || {};
        options.locale = options.locale || {};
        
        // Set the daysOfWeek based on UI mode
        options.locale.daysOfWeek = daysOfWeek;
        
        // Call the original daterangepicker method
        return originalDaterangepicker.call(this, options);
      };
    }

    $('input.datetimepicker_popover').livequery('input.datetimepicker_popover', function() {
      $(this).datetimepicker({
        timeFormat: "HH:mm:ss",
        dateFormat: 'MM dd,yy',
        beforeShow: function(){
          insideCalendar=true;
          closeCalendar=false;
        },
        onClose: function(){
          closeCalendar=true;
        }
      });
    });

    $("[rel=mouse-wheel]").livequery("[rel=mouse-wheel]", function(){
      $(this).on('mousewheel DOMMouseScroll', function (ev) {
          if (ev.originalEvent) { ev = ev.originalEvent; }
          var delta = ev.wheelDelta || -ev.detail;
          this.scrollTop += (delta < 0 ? 1 : -1) * parseInt($(this).data("scrollSpeed"));
          ev.preventDefault();
      });
    })

    $(document).on('mouseenter', "a[rel=more-agents-hover]", function(ev) {
          ev.preventDefault();
          var element = $(this);
          // Introducing a slight delay so that the popover does not show up
          // when just passing thru this element.

          var timeoutDelayShow = setTimeout(function(){
            clearTimeout(hidePopoverTimer);
            hideActivePopovers(ev);
            widgetPopup = element.popover('show');
            hoverPopup = true;
          }, 300);
          element.data('timeoutDelayShow', timeoutDelayShow);

        }).on('mouseleave', "a[rel=more-agents-hover]", function(ev) {
            clearTimeout($(this).data('timeoutDelayShow'));
            hidePopoverTimer = setTimeout(function() {
              $('.hover-card-agent').parent().remove();
            },1000);
      });

    $(document).on('mouseenter', "a[rel=contact-hover],[rel=hover-popover]", function(ev) {
        ev.preventDefault();
        var element = $(this);
        // Introducing a slight delay so that the popover does not show up
        // when just passing thru this element.
        var timeoutDelayShow = setTimeout(function(){
          clearTimeout(hidePopoverTimer);
          hideActivePopovers(ev);
          widgetPopup = element.popover('show');
          hoverPopup = true;
        }, 500);
        element.data('timeoutDelayShow', timeoutDelayShow);

      }).on('mouseleave', "a[rel=contact-hover],[rel=hover-popover]", function(ev) {
          clearTimeout($(this).data('timeoutDelayShow'));
          hidePopoverTimer = setTimeout(function() {
            if(widgetPopup) widgetPopup.popover('hide');
            hoverPopup = false;
          },1000);
      });

    $(document).on("click", "a[rel=widget-popover], a[rel=click-popover-below-left]", function(e){
        e.preventDefault();
        e.stopPropagation();
        clearTimeout(hidePopoverTimer);
        hoverPopup = false;
        hideActivePopovers(e);
        widgetPopup = $(this).popover('show');
      });

    $("body").on('input propertychange', 'textarea[maxlength]', function() {
        var maxLength = $(this).attr('maxlength');
        if ($(this).val().length > maxLength) {
            $(this).val($(this).val().substring(0, maxLength));
        }
    });

      // - Labels with overlabel will act a Placeholder for form elements
      $("label.overlabel").livequery("label.overlabel", function(){ $(this).overlabel(); });
      $(".nav-trigger").livequery(".nav-trigger", function(){ $(this).showAsMenu(); });
      $("input[rel=toggle]").livequery("input[rel=toggle]", function(){ $(this).itoggle(); });

      $("select.select2").livequery("select.select2", function(){
        if (!$(this).hasClass('select2-offscreen')) {
          var defaults = {
            minimumResultsForSearch:    10,
            dropdownOffset: true
          }
          $(this).select2($.extend( defaults, $(this).data()));
        }
      });
      window.cachedPicklist = window.cachedPicklist || {};
      $("input.select2").livequery("input.select2", function(){
        var _this = $(this);
        var multiSelect = _this.hasClass("multiple");
        if(_this.data("pagination")){
          var select2Opts = {
            allowClear: true,
            minimumResultsForSearch: 10,
            multiple: multiSelect,
            initSelection: function(ele,cb){
              var defaultValue = ele.data("default-value");
              if(defaultValue){
                if(multiSelect) {
                  cb(defaultValue);
                } else {
                  var id = ele.data("default-id") || defaultValue;
                  ele.select2("data",{id: id, text: defaultValue});
                  ele.data("default-value","").data("default-id","");
                }
              }else{
                cb({id: ele.val() || "", text: ele.val() || "..."});
              }
            },
            query: function(query){
              var url = _this.data("remote-url");
              var params = {
                page: query.page || 1
              };

              if(_this.data('search-param'))
                query.term && (params[_this.data('search-param')] = query.term);
              else
                params.search_params = query.term || '';

              if(_this.data("loading") && params.page != 1){//To prevent duplicate server calls while the data is loading
                return false;
              }
              if(_this.data("parent-id")){
                params.parent_id = _this.data("parent-id");
              }else if(_this.data("parent-name")){
                params.parent_name = _this.data("parent-name");
              }
              var workspaceId = jQuery('#user_belongs_to_workspace_ids').val();
              if(window.isMspClientModule && workspaceId) {
                params.workspace_id = workspaceId;
              }

              var paramStr = $.param(params);
              var brUtilObj = new BRPopulateUtil(window.businessRulesFormValidator, _this.data("field-name"));
              if(brUtilObj.isEnabled){
                params.page = -1;
              }
              if(_this.data("nested-level") && !(_this.data("parent-id") || _this.data("parent-name"))){
                query.callback({results:[]});
              }else if(window.cachedPicklist[url+paramStr] && query.page==1 && !query.term && !brUtilObj.isEnabled){
                query.callback(window.cachedPicklist[url+paramStr])
              }else{
                _this.data("loading", true);
                privateApiAjax({
                  url: url,
                  dataType: 'json',
                  data: params,
                  success: function (data) {
                    if(_this.data('result-name'))
                      data.results = data[_this.data('result-name')];
                    if(_this.data('per-page'))
                      data.more = data.results.length === parseInt(_this.data('per-page'))
                    var response = {
                      results: $.map(data.results, function (item) {
                        var id = multiSelect ? item.display_id : (item.id || item.name || "");
                        if (brUtilObj.isEnabled && !brUtilObj.isValidChoice(item, id)){
                          return null;
                        }
                        var resp = { id: id, text: item.name || "...", pid: item.picklist_id };
                        if(_this.data('result-name') === 'locations') {
                          resp.id = item.id;
                          resp.ancestry = item.ancestry;
                        }
                        return resp;
                      }),
                      more: data.more,
                    }
                    if(query.page==1 && !query.term && !brUtilObj.isEnabled){
                      window.cachedPicklist[url+paramStr] = response;
                    }
                    query.callback(response);
                  },
                  complete: function(){
                    _this.data("loading", false);
                  }
                });
              }
            },
          };
          // result-format will contain the name of a global scoped function to format the result
          if(_this.data('result-format') && window[_this.data('result-format')])
            select2Opts.formatResult = window[_this.data('result-format')];
          _this.select2(select2Opts);
          //$(this).select2('data', {id: $(this).val(), text: $(this).val()});
        }else{
          $(this).select2({tags: [],tokenSeparators: [","],
            formatNoMatches: function () {
            return "  ";
            }
          });
        }
      });

      // - Quote Text in the document as they are being loaded
      $("div.request_mail").livequery("div.request_mail", function(){ quote_text(this); });

      $("input.datepicker").livequery("input.datepicker", function(){ $(this).datepicker( $.extend( {}, $(this).data() , { dateFormat: getDateFormat('datepicker') }  )) });

      $('.contact_tickets .detailed_view .quick-action').removeClass('dynamic-menu quick-action').attr('title','');
      $('.quick-action.ajax-menu').livequery('.quick-action.ajax-menu', function() { $(this).showAsDynamicMenu();});
      $('.quick-action.dynamic-menu').livequery('.quick-action.dynamic-menu', function() { $(this).showAsDynamicMenu();});
      $('.group-agent').livequery('.group-agent', function() {
        $LAB.script(LAB_URL_LIST.itil_table_list).wait($.proxy(function(){
         $(this).groupAgentSelect();
        },this));
      });

      // - Tour My App 'Next' button change
      $(".tourmyapp-toolbar .tourmyapp-next_button").livequery(".tourmyapp-toolbar .tourmyapp-next_button", function(){
        if($(this).text() == "Next »")
           $(this).addClass('next_button_arrow').text('Next');
      });

      // !PULP to be moved into the pulp framework as a sperate util or plugin function
      $('body').on('afterShow', '[rel=remote]', function(ev) {
          var _self = $(this);
          if(!_self.data('loaded')) {
            _self.append("<div class='sloading loading-small loading-block'></div>");
            _self.load(_self.data('remoteUrl'), function(){
                _self.data('loaded', true);
                _self.trigger('remoteLoaded');
            });
          }
      });

      $('body').on('reload', '[rel=remote]', function(ev) {
        var _self = $(this);
        _self.empty();
        _self.data('loaded', false);
        _self.trigger('afterShow');
      });

    $('input[type=checkbox].iphone').each( function() {
        var el = $(this);
        var active_text = el.attr('data-active-text') || "Yes";
        var inactive_text = el.attr('data-inactive-text') || "No";
        el.wrap('<div class="stylised iphone" />');
        el = el.parent();
        el.append('<span class="text">' + active_text + '</span><span class="other"></span>');
        el.children('input[type=checkbox]').addClass('hide');

        el.bind('click', function(e) {
          e.preventDefault();
          e.stopPropagation();
          $(this).toggleClass('inactive');

          $(this).children('.text').text( $(this).hasClass('inactive') ? inactive_text : active_text);

          if ($(this).hasClass('inactive')) {
            $(this).children('input[type=checkbox]').removeAttr('checked');
          } else {
            $(this).children('input[type=checkbox]').attr('checked','checked');
          }

        });
      });

      $.validator.setDefaults({
        errorPlacement: function(error, element) {
          if (element.hasClass("portal-logo") || element.hasClass("portal-fav-icon")){
            error.insertAfter(element.parent());
          }
          else if(element.prop("type") == "checkbox"){
            element.parents("form").hasClass("catalog-fields-edit") ? error.insertAfter(element.parent().next()) : error.insertAfter(element.parent());
          }
          else if(element.hasClass("datepair")) {
            var errorLabel = element.parent().parent().find(".error").not("input");
            // if time input field has errors then don't remove the error label
            var isValidTime = element.data("is-valid-time") === true || element.siblings(".time_input").data("is-valid-time") === true;
            if(errorLabel.length > 0 && isValidTime) {
              errorLabel.remove();
            }
            if (error.text()) element.parent().siblings(".error").remove();
            error.insertAfter(element.parent());
          }
          else if(element.hasClass('mandate-attachment-input')){ // for business rules attachment field
            if(element.closest('.dropdown').length) // cloud attachments
                element.closest('.dropdown').after(error);
              else
                error.insertAfter(element.parent());
          }
          else if(element.hasClass('mandate-asset-input')){
            if(element.parent().hasClass("child_ci_field"))
              error.insertAfter(element);  
            else
              element.parent().find('[data-field-label="config_item_ids"]').after(error);
          }
          else if(element.attr('id') == 'helpdesk_tags'){  // for business rules tags in Asset - incident association
            var tag_value = jQuery('#helpdesk_tags').select2('val'),
                selectEle = element.parent().find('.select2-container');
            if ((tag_value && tag_value.length == 0) || tag_value == undefined){
              selectEle.addClass('error');
              error.insertAfter(element);
            }else if (selectEle.hasClass('error')){
              selectEle.removeClass('error');
            }
          }
          else {
            error.insertAfter(element);
          }
        },
        onfocusout: function( element ) {
          if ( !element.classList.contains("datepair") && !this.checkable( element ) && ( element.name in this.submitted || !this.optional( element ) ) ) {
            this.element( element );
          }
          var elementNode = jQuery(element);
          if( elementNode.parents("li").find("label.error").length > 0 && element.classList.contains("datepair") ) {
            elementNode.valid();
          }
          // whenever there is date value & custom time value present, then validate date time fields
          if (element.classList.contains("datepair") && elementNode.val() && elementNode.siblings(".datepair").val()) {
            elementNode.valid();
          }
        },
        success: function(label) {
          label.remove();
        },
        onkeyup: false,
        focusCleanup: false,
        focusInvalid: true,
        ignore:"select.nested_field:has(option[value='']:only-child), .portal_url:not(:visible), .ignore_on_hidden:not(:visible), input.mandatory_check:hidden, input.nested_field:hidden, .react-application *"
      });

      $(".image-lazy-load img").livequery(".image-lazy-load img", function(ev){
          $(this).unveil(200, function() {
              this.style.opacity = 1;
          });
      });
      $("ul.ui-form, .cnt").livequery("ul.ui-form, .cnt", function(ev){
        $(this).not(".dont-validate").parents('form:first').validate();
      })
      $("div.ui-form").livequery("div.ui-form", function(ev){
        $(this).not(".dont-validate").find('form:first').validate();
      })
      // $("form.uniForm").validate(validateOptions);
      $("form.ui-form").livequery("form.ui-form", function(ev){
        $(this).not(".dont-validate").validate();
      })
      // $("form[rel=validate]").validate(validateOptions);
      var validateOptions = {}
      validateOptions['submitHandler'] = function(form, btn) {
                                          // Setting the submit button to a loading state
                                          $(btn).button("loading")

                                          // IF the form has an attribute called data-remote then it will be submitted via ajax
                                          if($(form).data("remote")){
                                              $(form).ajaxSubmit({
                                                dataType: 'script',
                                                success: function(response, status){
                                                  // Resetting the submit button to its default state
                                                $(btn).button("reset");

                                                // If the form has an attribute called update it will used to update the response obtained
                                                  $("#"+$(form).data("update")).html(response)
                                                }
                                              })
                                          // For all other form it will be a direct page submission
                                          }else{
                                            setTimeout(function(){ 
                                              add_csrf_token(form);
                                              // Nullifies the form data changes flag, which is checked to prompt the user before leaving the page.
                                              $(form).data('formChanged', false);
                                              form.submit();
                                            }, 50)
                                          }
                                        }
      // Form validation any form append to the dom will be tested via live query and then be validated via jquery
      $("form[rel=validate]").livequery("form[rel=validate]", function(ev){
        $(this).validate($.extend( validateOptions, $(this).data()))
      })

    $(document).on('change', '#helpdesk_ticket_status', function(){
      if(!_.isEmpty(window.businessRulesFormValidator)) return;

      var required_closure_elements = $(".required_closure");
      if(required_closure_elements.length == 0)
        return
      var ticket_status = $('#helpdesk_ticket_status option:selected').val();
      if(ticket_status === "5" || ticket_status === "4" ){
        required_closure_elements.each(function(){
          element = $(this)
          if(element.prop("type") == "checkbox")
            element.prev().remove()
          element.parents("li:first").find("label .required_star").remove();
          element.parents("li:first").find("label").append('<span class="required_star">*</span>');
          element.addClass('required');
        })
      }
      else{
        required_closure_elements.each(function(){
          element = $(this)
          element.removeClass('required');
          element.parents("li:first").find('label.error').remove();
          element.parents("li:first").find('label .required_star').remove();
          if(element.prop("type") == "checkbox" && element.prev().attr('name') != element.attr('name')){
            var hidden_checkbox_input = FactoryUI.hidden(element.attr('name'), "0")
            element.before(hidden_checkbox_input)
            element.parent().siblings('label.error').remove()
          }
        })
      }
    });

    $(document)
      .on({
        "keyup": function(ev){
          selector = $(this).data("companion");
          if($(this).data("companionEmpty")) $(selector).val(this.value);
        },
        "focus": function(ev){
          selector = $(this).data("companion");
          $(this).data("companionEmpty", ($(selector) && $(selector).val().fs_strip() === ""));
        }
      }, "input[rel=companion]");

      sidebarHeight = $('#Sidebar').height();
      user_profile_page = $('.agent_view_page.esm_ux').length;
      var agentContentHeight = $('.agent_content').length ? $('.agent_content').height() : 0;
      if(!user_profile_page && sidebarHeight !== null && window.mode === "classic-ui") {
        var minHeight = Math.max(750, sidebarHeight);
        if (agentContentHeight) {
          minHeight = Math.max(minHeight, agentContentHeight);
        }
        $('#Pagearea').css("minHeight", minHeight + "px");
      }

        // window.location.hash handling moved in to `app/views/layouts/shared/_legacy_assets_scripts.html.erb` since DOMPurify was delay-loaded
    
        qtipPositions = {
          normal : {
            my: 'center right',
            at: 'center left'
          },
          top: {
            my: 'bottom center',  // Position my top left...
            at: 'top center' // at the bottom right of...
          },
          bottom : {
            my: 'top center',  // Position my top left...
            at: 'bottom center'
          },
          left : {
            my: 'top left',
            at: 'bottom  left'
          }
        };

        $(document).on('mouseenter', '.custom-tip, .custom-tip-top, .custom-tip-left, .custom-tip-bottom', function(ev) {
          config_position = qtipPositions['normal'];

          var classes = jQuery(this).data('tip-classes') || '';

          if ($(this).hasClass('custom-tip-top')) {
            config_position = qtipPositions['top'];
          }
          if ($(this).hasClass('custom-tip-bottom')) {
            config_position = qtipPositions['bottom'];
          }
          if ($(this).hasClass('custom-tip-left')) {
            config_position = qtipPositions['left'];
          }
          config_position['viewport'] = jQuery(window);

          $(this).qtip({
            overwrite: false,
            position: config_position,
            style: {
              classes : 'ui-tooltip-rounded ui-tooltip-shadow ' + classes,
              tip: {
                mimic: 'center'
              }
            },
            show: {
              event: ev.type,
              ready: true,
              delay: 300
            }
          }, ev);
        }).each(function(i) {
          $.attr(this, 'oldtitle', $.attr(this, 'title'));
          $(this).removeAttr('title');
        })

        menu_box_count = 0;
        fd_active_drop_box = null;

        function hideMenuItem(){
            $(".nav-drop .menu-box").hide();
            $(".nav-drop .menu-trigger").removeClass("selected");
        }

        $(document).on('click', ".nav-drop .menu-trigger", function(ev){
                ev.preventDefault();

                $(this).toggleClass("selected").next().toggle();

                if( !$(this).attr("data-menu-name") )
                        $(this, $(this).next())
                            .attr("data-menu-name", "page_menu_"+menu_box_count++);

                if($(this).attr("data-menu-name") !== $(fd_active_drop_box).attr("data-menu-name") ){
                    $(fd_active_drop_box).removeClass("selected").next().hide();
                }
                fd_active_drop_box = $(this);
            });

         $(document).on('click', '[rel=guided-tour]', function(ev) {
          ev.preventDefault();
          try {
            tour.run($(this).data('tour-id'),true);
          } catch(e) { }
        });


        $(".nav-drop li.menu-item a").bind("click", function(){
            hideMenuItem();
        });

        $(document).bind('click', function(e) {
            var $clicked = $(e.target);
            if (! $clicked.parents().hasClass("nav-drop"))
                hideMenuItem();

            if (! $clicked.parent().hasClass("request_form_options")){
              $("#canned_response_container").hide();
          }
        });

      flash = $("div.alert").not('[rel=permanent]');
      if(flash.get(0)){
         try{ closeableFlash(flash); } catch(e){}
      }

      $('body').on('click.freshdesk', '#scroll-to-top', function(ev) {
        if (window.mode === "modern-ui") {
          var container = $('#inner').length ? $('#inner') : $('.page-layout__page-wrapper');
          container.animate({ scrollTop: 0 }, 400);
        } else {
          $.scrollTo('body');
        }
      })

      $('#Activity .activity > a.notelink').livequery('#Activity .activity > a.notelink', function() {
        $(this).attr('data-pjax', '#body-container')
      });

      // If there are some form changes that is unsaved, it prompts the user to save before leaving the page.
      $(window).on('beforeunload', function(ev){
        var form = $('.form-unsaved-changes-trigger');
        if(form.data('formChanged')) {
          ev.preventDefault();
          return customMessages.confirmNavigate;
        }
      });

      $('.form-unsaved-changes-trigger').on('change', function() {
        $(this).data('formChanged', true);
      });
      
   });
})(jQuery);

var flashTimeOut = 0;
function closeableFlash(flash, timeout) {
	flash = jQuery(flash);
	timeout = timeout || 20000;
	jQuery("<a />").addClass("close").attr("href", "#").appendTo(flash).click(function (ev) {
		flash.fadeOut(600);
		return false;
	});
	if (!flash.hasClass("no_fade_notice")) {
		flashTimeOut = setTimeout(function () {
			if (flash.css("display") !== 'none')
				flash.hide('blind', {}, 500);
			clearTimeout(flashTimeOut);
		}, timeout);
	} else {
		clearTimeout(flashTimeOut);
	}
}

// Detect Windows OS
jQuery(document).ready(function(){
  if(navigator.userAgent.toLowerCase().indexOf("windows") != -1){
    jQuery('body').addClass('win_os');
  }
});

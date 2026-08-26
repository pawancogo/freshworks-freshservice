/**
 * @author venom
 * Genric core utility class for the application
 */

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

//Function to convert hex format to a rgb color
function rgb2hex(rgb) {
 rgb = rgb.match(/^rgb\((\d+),\s*(\d+),\s*(\d+)\)$/);
 return "#" + hex(rgb[1]) + hex(rgb[2]) + hex(rgb[3]);
}

function hex(x) {
  var hexDigits = new Array
        ("0","1","2","3","4","5","6","7","8","9","a","b","c","d","e","f");
  return isNaN(x) ? "00" : hexDigits[(x - x % 16) / 16] + hexDigits[x % 16];
 }

function textColor(val)
{
  if (typeof val == 'undefined' || val == 'transparent') return "black";

  return (parseInt(val.substr(1, 2), 16) + parseInt(val.substr(3, 2), 16) + parseInt(val.substr(5, 2), 16) < 400)? 'white': 'black';
}

// Utility methods for FreshWidget
function catchException(fn, message) {
  try {
    return fn();
  } catch(e) {
    log(message || "Freshdesk Error:", e);
  }
}

function freshdate(str) {
  var month_names = ['January','February','March','April','May','June','July','August','September','October','November','December'];
  var d =  parseUTCDate(str);

  var date_part = month_names[d.getMonth()] + " " + d.getDate() + " " + d.getFullYear();
  var time_part = pad(d.getMinutes(),2);

  if (d.getHours() > 12) {
    time_part = (d.getHours() - 12) + ":" + time_part + " PM";
  } else{
    time_part = d.getHours() + ":" + time_part + " AM";
  }

  return date_part + " @ " + time_part;
}

function parseUTCDate(str) {
  var date_parts  = str.match(/(\d+)/g);
  return new Date(date_parts[0], date_parts[1]-1, date_parts[2], date_parts[3], date_parts[4], date_parts[5]);
}

function plural( count, text1, text2 ){
   return(count + " " + ((parseInt(count) > 1) ? text2 : text1))
}

function totalTime(listClass, updateId){
 updateElement = jQuery(updateId);
 if(updateElement.data('staticTotal')) return false;

 total_hours = $$(listClass)
                .collect(function(t){ return jQuery(t).data('runningTime'); })
                .inject(0, function(acc, n) { return parseFloat(acc) + parseFloat(n); });

 updateElement.html(time_in_hhmm(total_hours));
}

function time_in_hhmm(seconds) {
  var hh = parseInt(seconds/3600), mm = Math.round((seconds % 3600) / 60), ss = seconds % 60;
  return pad2(hh) + ":" + pad2(mm);
}

function pad2(number) {
  return (number < 10 ? '0' : '') + number;
}


// Primarly for the form customizer page. Used for making the text unselectable
makePageNonSelectable = function(source){
  if (document.all) source.onselectstart = function () { return false; }; // Internet Explorer

  source.onmousedown = function () { return false; };           // Other browsers
};

// Image error problem
function imgerror(source){
    if (source.width <= 50) {
      source.src = PROFILE_BLANK_THUMB_PATH;
    } else {
      source.src = PROFILE_BLANK_MEDIUM_PATH;
    }
    // source.onerror = "";
    return true;
}


function default_image_error(source){
  // The various types are attachment | logo | favicon
  var type_class = source.getAttribute('data-type') || "attachment",
      class_name = ['', 'no-image-placeholder', 'no-image-'.concat(type_class) ];
  source.src = SPACER_IMAGE_PATH;
  source.className += class_name.join(" ");
  // source.onerror = "";

  return true;
}

// Adding leading zeros to a number
function pad(number, length) {
    var length = length || 2;
    var str = '' + number;
    while (str.length < length) {
        str = '0' + str;
    }
    return str;
}

// Normalizing Hours
function normalizeHours(value){
   return value.split( new RegExp( "\\s*:\\s*", "gi" ) ).collect(function(s) {
     return pad(s);
   }).join(':')

}

// Getting Paramater Value
function getParameterByName(name, url)
{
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

// Reorder show hide functions
function showSortableForm(buttonid, listid, formid){
  jQuery("#"+listid).hide();
  jQuery("#"+buttonid).hide();
  jQuery("#"+formid).fadeIn(300);
}

function hideSortableForm(buttonid, listid, formid){
  jQuery("#"+listid).fadeIn(300);
  jQuery("#"+buttonid).show();
  jQuery("#"+formid).hide();
}

//Bitly url shortner, Not currently used (update the API key)
function get_short_url(long_url, callback)
{
    jQuery.getJSON(
        "http://api.bitly.com/v3/shorten?callback=?",
        {
            "format": "json",
            "apiKey": "dummy",
            "login": "freshdesk",
            "longUrl": long_url
        },
        function(response)
        {
            callback(response.data.url);
        }
    );
}

// Delay in typing of search text
var delay = (function(){
  var timer = 0;
  return function(callback, ms){
      clearTimeout (timer);
      timer = setTimeout(callback, ms);
  };
})();

// Inserting Text at the place where a cursor is currently
function insertTextAtCursor(el, text) {
    var val = el.value, endIndex, range;
    if (typeof el.selectionStart != "undefined" && typeof el.selectionEnd != "undefined") {
        endIndex = el.selectionEnd;
        el.value = val.slice(0, endIndex) + text + val.slice(endIndex);
        el.selectionStart = el.selectionEnd = endIndex + text.length;
        el.focus();
    } else if (typeof document.selection != "undefined" && typeof document.selection.createRange != "undefined") {
        el.focus();
        range = document.selection.createRange();
        range.collapse(false);
        range.text = text;
        range.select();
    }
}

function helpdesk_submit(url, method, params){
   var form = $("tickets-expanded");
   if(method) form.down('input[name=_method]').value = method;

   (params || []).each(function(p){
      var source = $(p);
      var field = new FS_Element('input', {
                     type: 'hidden',
                     value: source.value
                   });
          field.name = source.name;
          field.value = source.value;
          form.appendChild(field);
   });
   form.action = url;
   form.submit();
}

function reply_multiple_submit( url, method, params){
  var form = $("replymultiple");
  jQuery("input[type='file'][id*='_file']").prop("disabled", true);

  (params.concat(jQuery('#tickets-expanded [name="ids[]"]').get()) || []).each(function(item){
    item = $(item);
    if(item.name == 'ids[]' && !item.checked) return;
    if(jQuery(item).attr("multiple") == "multiple") {
        var value = jQuery(item).val();
        if(!value) {
          value = [''];
        }
        for(var i = 0; i < value.length; i++) {
            form.appendChild(new FS_Element('input', {type: 'hidden', name: item.name, value: value[i]}));
        }
      } else {
        form.appendChild(new FS_Element('input', {type: 'hidden', name:  item.name, value: item.value}));
      }
  });
  form.action = url;
  form.submit();
}



function setSelRange(inputEl, selStart, selEnd) {
   if (inputEl.setSelectionRange) {
    inputEl.focus();
    inputEl.setSelectionRange(selStart, selEnd);
   } else if (inputEl.createTextRange) {
    var range = inputEl.createTextRange();
    range.collapse(true);
    range.moveEnd('character', selEnd);
    range.moveStart('character', selStart);
    range.select();
   }
}

function setCaretToPos(input, pos) {
  setSelRange(input, pos, pos);
}

function construct_reply_url(to_email, account_full_domain){
   email_split  = to_email.split("@");
   email_name   = email_split[0]||'';
   email_domain = email_split[1]||'';

   account_full_domain = account_full_domain.toLowerCase();
   reply_email  = "@"+account_full_domain;

   if(email_domain.toLowerCase() == account_full_domain){
      reply_email = email_name + reply_email;
   }
   else{
      reply_email = email_domain.replace(/\./g,'') + email_name + reply_email;
   }
   return reply_email;
}

// Utility for setting a post param hidden variable for forms
function setPostParam(form, name, value){
  var paramDom = jQuery(form).find("[name="+name+"]")
  if(!paramDom.get(0))
    paramDom = jQuery("<input type='hidden' name='"+name+"' />").appendTo(form)

  paramDom.val(value)
}


   // Quoted Addition show hide
   function quote_text(item, options){
        options = options || {}
        if (!jQuery(item).attr("data-quoted") || options["force_quote"]) {
           //Quoted Text Exists
           var quoted=jQuery(item).find("div.quote").data("quote-status");
           var fwd_email=jQuery(item).find("div.quote").data("fwd-email");
           var show_hide = jQuery("<a href='#' data-visible = false data-vis-true = '"+I18n.t("js_translations.redactor.show_quoted_text")+"' data-vis-false = '"+I18n.t("js_translations.redactor.hide_quoted_text")+"' title='"+I18n.t("js_translations.redactor.show_quoted_text")+"'/>").addClass("q-marker tooltip").text("");
            if(quoted || fwd_email)// New flow for new notes created after this commit
            {
              jQuery(item).find("div.quote").first().prepend(show_hide) 
              show_hide.bind("click", function(ev){
              ev.preventDefault(); 
              if(!jQuery(this).parent().find("div.freshdesk_quote").length)
              {   
                 var noteId=jQuery(this).parent().data("note-id");
                 var currentElement=jQuery(this).parent();
                 var ticketId = jQuery(this).closest(".article-content").data("ticket");
                 get_full_text_html(noteId,currentElement, ticketId);
               }                 
               toggle_quoted_text(this,"div.freshdesk_quote");               
            });
            }
            else
            {
             child_quote=jQuery(item).find("div.freshdesk_quote").first().prepend(show_hide).children("blockquote.freshdesk_quote")
             child_quote.hide();
             show_hide.bind("click", function(ev){
               ev.preventDefault();
               toggle_quoted_text(this,"blockquote.freshdesk_quote")
            });      
            }
            jQuery(item).removeClass("request_mail");
            jQuery(item).attr("data-quoted", true);
   }
 }



 function toggle_quoted_text(item,class_name)
 {
   var olderVisibility=jQuery(item).data("visible");
   jQuery(item).data("visible",!jQuery(item).data("visible"));
    jQuery(item).siblings(class_name).toggle();
    var title=jQuery(item).data("vis-"+olderVisibility);
    jQuery(item).attr("title",title);
 } 


 function get_full_text_html(noteId,currentElement, ticketId)
 {
   ticketId = ticketId || TICKET_DETAILS_DATA["displayId"]
   jQuery.ajax({
              url: '/helpdesk/tickets/'+ticketId+'/conversations/full_text',
              data: { id: noteId },
              success: function(response){              
                if(response!=""){
                    var index =response.indexOf('<div class="freshdesk_quote">');
                    if(index!=-1)
                    {  
                    var quoted_text=response.slice(index);                 
                    jQuery(currentElement).append(quoted_text);
                  }
                  else
                  {
                    jQuery(currentElement).hide();
                  }
                }
              }
  });
 }



active_dialog = null;

// JQuery plugin that customizes the dialog widget to load an ajax infomation
(function( $ ){
   var methods = {
        init : function( options ) {
          return this.each(function(i, item){
            curItem = $(item);
            var dialog = null;
            curItem.click(function(e){
              e.preventDefault();

              var $this = $(this),
                  dialog = $this.data("dialog2"),
                  width = $this.data("width") || '750px',
                  position = 'top',
                  href = $this.data('url') || this.href,
                  params = $this.data('parameters');

              if(window.hasUpdatedPlugins){
                position = {
                    my: 'center top',
                    at: 'center top'
                }
              }

              if(dialog == null){
                  dialog = $("<div class='sloading' />")
                              .html("<br />")
                              .dialog({  modal:true, width: width, height:'auto', position: position,
                                         title: this.title, resizable: false,
                                         close: function( event, ui ) {

                                          if($this.data("destroyOnClose"))
                                              $this.dialog2("destroy")
                                         } });

                  active_dialog = dialog.load(href, params || {}, function(responseText, textStatus, XMLHttpRequest) {
                                                   dialog.removeClass("sloading");
                                                   dialog.css({"height": "auto"});
                                                });

                  $this.data("dialog2", dialog)

               }else{
                  dialog.dialog("open");
               }
            });
          });
        },
        destroy : function( ) {
          return this.each(function(){
            var $this = $(this),
                dialog = $this.data('dialog2');

            $(window).unbind('.dialog2');
            $this.removeData('dialog2');
            $el = dialog.dialog("destroy")
            $el.remove()

            dialog = null;
          })
        },
        show : function( ) { },
        hide : function( ) {
          return this.each(function(){
            console.log('Calling hide event');
          });
          // console.log('Calling the hide event');
          // console.log('Data part is : ' + $(this).data('destroy-on-close'));
          // if ($(this).data('destroy-on-close') === true ) {
          //   $(this).dialog('destroy');
          // }
        },
        update : function( content ) { },
        close: function (ev, ui) {

          return this.each(function(){
            console.log('Calling close event');
          });
        }
   };



  $.fn.dialog2 = function( method ) {
    // Method calling logic
    if ( methods[method] ) {
      return methods[ method ].apply( this, Array.prototype.slice.call( arguments, 1 ));
    } else if ( typeof method === 'object' || ! method ) {
      return methods.init.apply( this, arguments );
    } else {
      $.error( 'Method ' +  method + ' does not exist on jQuery.dialog2' );
    }
  };

  // usage: $('p').autoLink()
  $.fn.autoLink = function() {
    this.contents()
      .filter(function() { return this.nodeType === 3})
      .each(function(i, node) {
        if (node.nodeValue.match(/https?:/)) {
          $(node).replaceWith(
            node.nodeValue.replace(/(https?:\/\/\S+)/g, "<a href=\"$1\" target=\"_blank\">$1</a>")
          );
        }
      }
    );
    return this;
 };

	//usage: $('#some-id').removeTip()
	$.fn.removeTip = function () {
		try {
			var twipsy = $(this).data('twipsy');
			if (twipsy) {
				twipsy.$tip.remove();
			}

		} catch(e) {}
	}

 $(document).bind('mousedown', function(e) {
  var $target = $(e.target);
    if($target.hasClass("select2-choice") || $target.hasClass("item-in-menu") || $target.closest('.workspace-contents').length) return;
    if ($target.parents().is(".fd-ajaxmenu, .fd-ajaxmenu .contents, .profile_info, .select2-container")) { return };
    if($(this).data("active-menu")){ 
      var feedbackContainer = jQuery('#feedback-form:visible');

      if($target.data("menu-active-skip") || feedbackContainer.length) { return; }

      if(!$target.data("menu-active")) hideActiveMenu();
      else setTimeout(hideActiveMenu, 500);
    }
 });

 hideActiveMenu = function (){
    var element = $(document).data("active-menu-element");
    $(element).removeClass("active-nav-menu");
    if($(element).data("animation-delay"))
      window.fdMenuTimeout = setTimeout(function() { $(element).hide().css("visibility", "hidden"); }, parseInt($(element).data("animation-delay")));
    else
      $(element).hide().css("visibility", "hidden");
    $($(document).data("active-menu-parent")).removeClass("selected");
    $(document).data({"active-menu": false});
 }

 var addSearch = function(containerEle){
   var childEle = containerEle.find("a, li");
    containerEle.addClass("search-enabled").find(".search_container,.no_results").remove();
    var searchBoxPlaceholder = containerEle.data('search-placeholder') || I18n.t("js_translations.search_for_a_view");
    var txt_box_container = $('<div class="search_container"><i class="ficon-search"></i><input class="menu_search" type="text" placeholder="'+ searchBoxPlaceholder +'" data-menu-active-skip=true/></div>');
    containerEle.prepend(txt_box_container);
    var no_results = $('<div class="no_results hide"> '+I18n.t("js_translations.no_match_results") +' </div>');
    containerEle.append(no_results);
    var search_box = containerEle.find(".menu_search");
    search_box.bind('keydown, keypress', function(e){
      if(e.keyCode == 13) 
        return false;
    });
    search_box.on('input',function(e) {
      switch (e.keyCode) {
        case ItilUtil.KEYS.DOWN:
        case ItilUtil.KEYS.UP:
        case ItilUtil.KEYS.ENTER:
          e.preventDefault();
          e.stopPropagation();
          break;
        default:
          e.preventDefault();
          e.stopPropagation();
          var search_txt = search_box.val();
          var regExp = new RegExp(search_txt.trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i');
          var filteredRes = childEle.addClass("hide").filter(function() {
            return regExp.test($(this).text().trim());
          }).removeClass("hide");
          containerEle.find(".no_results").toggleClass("hide",filteredRes.length>0);
          containerEle.find(".contents").toggleClass("hide",filteredRes.length==0);
          if(!filteredRes.length){
            containerEle.find(".seperator").hide();
          }else{
            var seperator = containerEle.find(".seperator");
            var filteredResPrevNext = seperator.prevAll("a:visible,li:visible").length>0 && seperator.nextAll("a:visible,li:visible").length > 0;
            if(filteredResPrevNext){
              seperator.show();
            }else{
              seperator.hide();
            }
          }
      }
    });

 }

 $.fn.showAsMenu = function(id){
    this.each(function(i, node){
       if($(node).data("showAsMenu")) return;
       var elementid = id || node.getAttribute("menuid");
       $(node).bind("click", function(ev){
           ev.preventDefault();

           if($(document).data("active-menu-parent") == this)
            clearTimeout(window.fdMenuTimeout);

           elementid = id || node.getAttribute("menuid");
           element = $(elementid).css("visibility", "visible").addClass('active-nav-menu').show();

           element.bind("keydown", function(ev) {
            if(ev.type === "keydown" && ev.keyCode === 27) {
                $(elementid).css("visibility", "hidden").removeClass('active-nav-menu').hide();
            }
           });
        
           $(document).data({ "active-menu": true, "active-menu-element": element, "active-menu-parent": this });
           
           $(element).data("menu-active-skip", $(element).hasClass('fd-menu'));
           $(element).find("a, li").data("menu-active", true);
           $(node).addClass("selected");
           element.find(".no_results").addClass("hide");

           // To highlight first item in left view menu while using keyboard
           if(element.find(".menu_search").length > 0)
              element.find(".menu_search").val("").trigger("input").focus();
           else
           {
             if($('body').hasClass("keyboard-user"))
                $(elementid).find("a").first().focus();
           }
           element.find(".seperator").show();
        });
        $(node).data("showAsMenu", true);
        if($(node).data("searchable") && $(elementid).find("a, li").length>10){
          addSearch($(elementid));
        }
     });
   };

  $.fn.showAsAjaxMenu = function(){
    this.each(function(i, node){

      $(node).bind("click", function(ev){
        ev.preventDefault();
        ev.stopPropagation();

        //Dynamic Menu count is just used to give an ID to the menus, so that they can be hidden properly.
        if ($(node).data('options-fetched') != true) {
          if (typeof($(document).data('dynamic-menu-count')) == "undefined") {
            $(document).data('dynamic-menu-count',0);
          }
          menuid = $(document).data('dynamic-menu-count') + 1;
          $(document).data('dynamic-menu-count',menuid);

          menu_container = $('<div>');
          menu_container.attr('id',"menu_" + menuid);
          menu_container.data('parent',$(node));
          menu_container.addClass('sloading loading-small fd-ajaxmenu');
          menu_container.html('<div class="contents"></div>');
          menu_container.insertAfter($(node));

          $(node).data('menuid',"menu_" + menuid);

          $.ajax({
            url: $(node).data('options-url'),
            success: function (data, textStatus, jqXHR) {
              $('#menu_' + menuid).removeClass('sloading loading-small');
              $('#menu_' + menuid + ' .contents').html(data);

              //Setting the Active Element
              match_found = false;
              text_to_match = $(node).children('.result').first().text();
              $('#menu_' + menuid + ' .contents').children().each(function(i) {
                if (!found && $(this).data('text') == text_to_match || $(this).text() == text_to_match) {
                  $(this).addClass('active').prepend('<span class="icon ticksymbol"></span>');
                  match_found = true;
                }
              });


              $(node).data('options-fetched',true);
            }
          });
        }

        menu = $('#' + $(node).data('menuid'));
        menu.show().css('visibility','visible');
        $(document).data({ "active-menu": true, "active-menu-element": menu, "active-menu-parent": node });

        $(node).addClass("selected");
      });
    });
  };

  $.fn.showPreloadedMenu = function(){
    this.each(function(i, node){

      $(node).bind("click", function(ev){
        ev.preventDefault();
        ev.stopPropagation();

        if ($(node).data('options-fetched') != true) {
          if (typeof($(document).data('dynamic-menu-count')) == "undefined") {
            $(document).data('dynamic-menu-count',0);
          }
          menuid = $(document).data('dynamic-menu-count') + 1;
          $(document).data('dynamic-menu-count',menuid);
          menu_container = $('<div>').attr('id',"menu_" + menuid)
                          .addClass('sloading fd-ajaxmenu')
                          .html('<div class="contents"></div>')
                          .data('parent',$(node));

          menu_container.find('.contents').append($($(node).data('options')).html());
          menu_container.insertAfter($(node));
          $(node).data('menuid',"menu_" + menuid);
          $(node).data('options-fetched',true)
          menuid = "menu_" + menuid;

          text_to_match = $(node).children('.result').first().text();
          match_found = false;
          $('#' + menuid + ' .contents').children().each(function(i) {
            if (!match_found && ($(this).data('text') == text_to_match || $(this).text() == text_to_match)) {
              $(this).addClass('active').prepend('<span class="icon ticksymbol"></span>');
              match_found = true;
            }
          });

        } else {
          menuid = $(node).data('menuid');
        }
        menu = $('#' + menuid);
        menu.show().removeClass('loading').css('visibility','visible');
        $(document).data({ "active-menu": true, "active-menu-element": menu, "active-menu-parent": node });

        $(node).addClass("selected");
      });
    });
  };
  // jQuery autoGrowInput plugin by James Padolsey
  // See related thread: http://stackoverflow.com/questions/931207/is-there-a-jquery-autogrow-plugin-for-text-fields
  $.fn.autoGrowInput = function(o) {

    o = $.extend({
        maxWidth: 1000,
        minWidth: 0,
        comfortZone: 70
    }, o);

    this.filter('input:text').each(function(){

        var minWidth = o.minWidth || $(this).width(),
            val = '',
            input = $(this),
            testSubject = $('<tester/>').css({
                position: 'absolute',
                top: -9999,
                left: -9999,
                width: 'auto',
                fontSize: input.css('fontSize'),
                fontFamily: input.css('fontFamily'),
                fontWeight: input.css('fontWeight'),
                letterSpacing: input.css('letterSpacing'),
                whiteSpace: 'nowrap'
            }),
            check = function() {

                if (val === (val = input.val())) {return;}

                // Enter new content into testSubject
                var escaped = val.replace(/&/g, '&amp;').replace(/\s/g,'&nbsp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
                testSubject.html(escaped);

                // Calculate new width + whether to change
                var testerWidth = testSubject.width(),
                    newWidth = (testerWidth + o.comfortZone) >= minWidth ? testerWidth + o.comfortZone : minWidth,
                    currentWidth = input.width(),
                    isValidWidthChange = (newWidth < currentWidth && newWidth >= minWidth)
                                         || (newWidth > minWidth && newWidth < o.maxWidth);

                // Animate width
                if (isValidWidthChange) {
                    input.width(newWidth);
                }

            };

        testSubject.insertAfter(input);

        $(this).bind('keyup keydown blur update', check);

    });
    return this;
  };

})( jQuery );

(function( $ ){
   var methods = {
        init : function( options ) {
          return this.each(function(){
            $this = $(this);
            dialogid = this.id + "_dialog";
            dialogcontent = this.id + "_dialogcontent";
            var dialog = null;
            $("body").prepend('<div id="'+dialogid+'" class="modal hide fade"><div class="modal-header"><a href="#" class="close"></a><h3 class="title">'+ this.title +'</h3></div><div id="'+dialogcontent+'"><p class="sloading loading-small loading-block" ></p></div></div>');

            $("#"+dialogid).data({"content": dialogcontent, "href": $this.attr("href")});
            $this.attr("data-controls-modal", dialogid);
            $this.attr("data-backdrop", true);
            $this.attr("data-keyboard", true);

            $this.modal();

            $("#"+dialogid).bind('shown', function(){
               self = $(this)
               if(!self.attr("ajax-loaded")){
                  $("#"+self.data("content")).load(self.data("href"), {}, function(responseText, textStatus, XMLHttpRequest) {
                     self.attr("ajax-loaded", true);
                     self.find('.close-dialog').click(function(){
                        self.modal("hide");
                     });
                  });
               }
            });
          });
        }
   };

  $.fn.modalAjax = function( method ) {
    // Method calling logic
    if ( methods[method] ) {
      return methods[ method ].apply( this, Array.prototype.slice.call( arguments, 1 ));
    } else if ( typeof method === 'object' || ! method ) {
      return methods.init.apply( this, arguments );
    } else {
      $.error( 'Method ' +  method + ' does not exist on jQuery.dialog2' );
    }
  };


  $.fn.animateHighlight = function(originalBg, highlightColor, duration) {
    var highlightBg = highlightColor || "#FFFF9C";
    var animateMs = duration || 1500;
    var originalBg = originalBg || 'transparent';
    var element_animated = $(this);
    element_animated.stop().css("background-color", highlightBg);
    element_animated.animate({backgroundColor: originalBg }, animateMs, function () {
      element_animated.css({'background-color':''});
    });
  };


})( jQuery );


setCookie = function (name,value,expires_in_days,path)
{
  var exdate=new Date();
  exdate.setDate(exdate.getDate() + expires_in_days);
  var c_value=escape(value) + ((expires_in_days==null) ? "" : "; expires="+exdate.toUTCString()) + '; path=' + ( (path ==null) ? '/' : path);
  document.cookie=name + "=" + c_value;
}

getCookie = function(name)
{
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

deleteCookie = function(name, path)
{
  setCookie(name,'',-1,path);
}
supports_html5_storage = function() {
  try {
    return 'localStorage' in window && window['localStorage'] !== null;
  } catch (e) {
    return false;
  }
}

var keyed_up = 0;
function simpleTimedSearch(element, url, time){
  jQuery(element).keyup(function(ev){
    if(ev.keyCode <= 90 && ev.keyCode >= 46 || ev.keyCode == 8)
    {
      keyed_up = keyed_up+1;
      var key_now = keyed_up;
      search_string = jQuery(element).val();
      setTimeout(function(){
        if(key_now == keyed_up){
          new Ajax.Request(url+"&search_string="+search_string,
          {
              asynchronous: true,
              evalScripts: true,
              method: 'get'
          });
        }
      }, time);
    }
  });
}

function fetchCannedResponses(folder_id) {
    jQuery('#ca_responses-'+folder_id).show();
    jQuery('#ca_responses-'+folder_id).siblings().hide();
}

// function fetchResponses(url, element){
//   var elem = jQuery(element)
//   var use_id = "responses"+elem.data('folder');
//   if (!elem.hasClass('folderSelected'))
//   {
//     if(elem.hasClass('clicked'))
//     {
//       var response_old = jQuery('#fold-list .list2').detach();
//       jQuery('#cf_cache').append(response_old);
//       jQuery('#fold-list').append(jQuery('#'+use_id));
//     }
//     else
//     {
//       var temp_resp = jQuery('.list2').detach();
//       jQuery('#cf_cache').append(temp_resp);
//       jQuery('#fold-list').append('<div id="responses" class="list2"></div>');
//       jQuery('#responses').addClass('sloading loading-small');
//       jQuery.getScript(url, function(){
//       jQuery('#responses').attr('id', use_id);
//       elem.addClass('clicked');
//       });
//     }
//   }
// }

function trim(s){
  return s.replace(/^\s+|\s+$/g, '');
}

function typeString(o) {
  if (typeof o != 'object')
    return typeof o;

  if (o === null)
      return "null";
  //object, array, function, date, regexp, string, number, boolean, error
  var internalClass = Object.prototype.toString.call(o)
                                               .match(/\[object\s(\w+)\]/)[1];
  return internalClass.toLowerCase();
}

function trimArray(s){
  if(typeString(s) == 'array'){
    for(i=0; i<s.length; i++)
      s[i] = trimArray(s[i]);
    return s;
  }
  return s.replace(/^\s+|\s+$/g, '');
}


function escapeJSON(str) {
  return str
    .replace(/[\\]/g, '\\\\')
    .replace(/[\"]/g, '\\\"')
    .replace(/[\/]/g, '\\/')
    .replace(/[\b]/g, '\\b')
    .replace(/[\f]/g, '\\f')
    .replace(/[\n]/g, '\\n')
    .replace(/[\r]/g, '\\r')
    .replace(/[\t]/g, '\\t');
};

jQuery.fn.serializeObject = function(){

        var self = this,
            json = {},
            push_counters = {},
            patterns = {
                "validate": /^[a-zA-Z][a-zA-Z0-9_]*(?:\[(?:\d*|[a-zA-Z0-9_]+)\])*$/,
                "key":      /[a-zA-Z0-9_]+|(?=\[\])/g,
                "push":     /^$/,
                "fixed":    /^\d+$/,
                "named":    /^[a-zA-Z0-9_]+$/
            };
        this.build = function(base, key, value){
            base[key] = value;
            return base;
        };
        this.push_counter = function(key){
            if(push_counters[key] === undefined){
                push_counters[key] = 0;
            }
            return push_counters[key]++;
        };
        var serializedArray = jQuery(this).serializeArray();
        jQuery.each(serializedArray, function(){

            // skip invalid keys
            if(!patterns.validate.test(this.name)){
                return;
            }

            var k,
                keys = this.name.match(patterns.key),
                merge = this.value,
                reverse_key = this.name;
            if (jQuery(self).find('[name="'+this.name+'"]').hasClass("array"))
            {
              merge = merge.replace(/\s/g, '');
              merge = merge.split(',');
            }
            else if(jQuery(self).find('[name="'+this.name+'"]').hasClass("datetimepicker_popover")){
              merge = new Date(merge);
              epoch_sec = merge.getTime() + (1100*60000);
              merge = (new Date(epoch_sec)).toISOStringCustom().trim();
            }
            else if (jQuery(self).find('[name="'+this.name+'"]').hasClass("tempo"))
            {
              this.name = keys[0] + '[' + keys[1] + ']'
              keys.pop();
              merge = parseFloat(merge);
              reverse_key = this.name
            }
            else if (jQuery(self).find('[name="'+this.name+'"]').hasClass("numeric"))
            {
              merge = parseFloat(merge);
            }
            while((k = keys.pop()) !== undefined){
                
                // adjust reverse_key
                reverse_key = reverse_key.replace(new RegExp("\\[" + k + "\\]$"), '');

                // push
                if(k.match(patterns.push)){
                    merge = self.build([], self.push_counter(reverse_key), merge);
                }

                // fixed
                else if(k.match(patterns.fixed)){
                    merge = self.build([], k, merge);
                }

                // named
                else if(k.match(patterns.named)){
                    merge = self.build({}, k, merge);
                }
            }

            json = jQuery.extend(true, json, merge);
        });
        return json;
    };

Number.prototype.toTime = function(format) {
  return (new Date())
          .clearTime()
          .addSeconds(this)
          .toString(format || "mm:ss");
}
String.prototype.capitalize = function() {
    return this.charAt(0).toUpperCase() + this.slice(1);
}

String.prototype.humanize = function() {
    return this.replace(/_/, " ");
}
Date.prototype.toISOStringCustom = function() {
        function pad(n) { return n < 10 ? '0' + n : n }
        return this.getFullYear() + '-'
            + pad(this.getMonth() + 1) + '-'
            + pad(this.getDate()) + 'T'
            + pad(this.getHours()) + ':'
            + pad(this.getMinutes()) + ':'
            + pad(this.getSeconds()) +"."+pad(this.getMilliseconds()) +"+1100";
    };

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

jQuery.scrollTo = function(element, options) {
  var defaults = {
    speed: 500,
    offset: jQuery('#sticky_header').outerHeight(true) + 50
  };
  var opts = jQuery.extend({}, defaults, options || {});
  var el = jQuery(element);
  if(el.length > 0)
    jQuery('body, html').animate({
      scrollTop: el.offset().top - opts.offset
    }, opts.speed);
};


function trigger_event(event_name, event_data){
  jQuery(document).trigger( event_name , event_data );
  return true;
};

// Window tab section based on anchor url
function hashTabSelect(hash){
  jQuery.each(hash, function(index, value){
    setTimeout(function(){
      catchException(function(){
        jQuery(DOMPurify.sanitize(value) + "-tab").trigger('click');
      }, "Error in File globalinit.js");
    }, ((index+1)*10) )
  });
}

function storeInLocalStorage(key, value) {
  localStorage.setItem(key, ItilUtil.protoJSONStringify(value));
}

function getFromLocalStorage(key_name) {
  return JSON.parse(localStorage.getItem(key_name))
}

function highlight_code() {
    jQuery('[rel="highlighter"]').each(function(i,element){
        var brush, attr = jQuery(element).attr('code-brush');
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
    SyntaxHighlighter.highlight();
}

function inMobile(){
  return (/(iPhone|iPod|iPad|BlackBerry|Android)/.test(navigator.userAgent))
}

function preventDefault(event) {
  if(event.preventDefault())
    event.preventDefault();
  else
    event.returnValue = false;
}

function getKeyFromValue(object,value){
  var key;
  for(var i in object){
      if (object.hasOwnProperty(i) && object[i] === value) {
          key = i;
          break;
      }
  }
  return key;
}

/**
 * Use to validate whether the ui loaded inside iframe or browser
 * mainly used in marketplace v2 native app integration workflow
 *  
 * @returns {Boolean} 
 */
function inIframe () {
  try {
      return window.self !== window.top;
  } catch (e) {
      return true;
  }
}

function uniqueCodeGenerator(name){
    var namearr = name.split('');
    var hash = 0;
    namearr.each(function (char) {
      hash = char.charCodeAt(0) + ((hash << 5) - hash)
    });
    return hash % 5;
}

var GetCannedResponse = {
  init: function(ticket_id, ca_resp_id, element, isTicketNotTemplate){

    var path = "/helpdesk/canned_responses/show";

    var params = "?ca_resp_id="+ca_resp_id+"&tkt_cr=true";
    
    if(isTicketNotTemplate) {
      params+="&is_tkt=true";
    }

    var method = 'POST';

    if(ticket_id) {
      method = 'GET';
      path = path + "/"+ ticket_id;
    }
    var url = path + params;
    
    jQuery(element).addClass("response-loading");
    jQuery.ajax({   
      type: method,
      url: url,
      contentType: 'application/text',
      dataType: "script",
      async: true,
      success: function(data){     
        jQuery(element).removeClass("response-loading");
        jQuery(element).qtip('hide');
        //jQuery('[data-dismiss="modal"]').trigger('click')
        jQuery(element).closest(".modal-body").parent().find('[data-dismiss="modal"]').trigger("click");

      }
    });
    return true;
  }
}

/*
  jquery multiselect checkbox plugin

  required options to pass while initializing plugin

  1.Name for dropdown
  2.Button name
  3.Class name for custom styling
  4.Options for dropdown
  5.Apply/Cancel Button functionality
  6.On select functionality
  7.Select all/Clear functionality

  <div class="multiselect_checkbox_wrapper"></div> add this to dom and init multiselect_checkbox_wrapper plugin 
*/

jQuery.fn.multiselect_checkbox_wrapper = function(options){
  // pjax issue
  this.empty();
  this.addClass('btn-group');
  this.off('.multiselect_checkbox_wrapper');
  this.append(HBSUtils.getTemplate('components/multiselect_checkbox')({ 
    button_name: options.button_name, 
    custom_class: options.custom_class, 
    options: options.options,
    apply_btn_name: options.apply_btn_name || I18n.t('js_translations.apply'),
    apply_btn_class_name: 'mcw_save'
  }));    
  options.dropdown = this.find('.dropdown-menu ul');
  options.search_dom = this.find('.dropdown-menu .select2-input');
  if(options.tfs) // Making changes for ticket field suggester page
  {
  jQuery(options.search_dom).attr("placeholder",I18n.t("js_translations.tfs.search"));
  this.find('.dropdown-menu .select_and_clear').remove();
  this.find('.dropdown-menu .ficon-search').remove();
  if(options.options.length <=8){
    jQuery(options.search_dom).remove();
    this.find('.dropdown-menu .select2-search').remove();
    jQuery(options.dropdown).addClass("multiselect_adjust")

  }
  var spanTag = this.find('.dropdown-toggle')
  spanTag.find('.caret').remove();
  spanTag.prepend(jQuery("<i class='rounded-add-icon add'></i>"));
  }

  this.on('click.multiselect_checkbox_wrapper', '.dropdown-menu', function(e){
    e.stopPropagation();
  });

  jQuery(document).on('click.multiselect_checkbox_wrapper', function(e){
    var mcw_input = jQuery('.multiselect_checkbox_wrapper').find('.select2-input');
    mcw_input.each(function(i,e){
      jQuery(e).val('').trigger('keyup');
      jQuery('.twipsy').hide();
    });
  });

  this.on('click.multiselect_checkbox_wrapper', '.dropdown-toggle', function(e){
    setTimeout(function(){ ItilUtil.handleEllipsis() }, 200);
  });

  // reset input and close dropdown
  this.on('click.multiselect_checkbox_wrapper', '.footer .btn', function(e){
    var parent = jQuery(this).parents('.multiselect_checkbox_wrapper');
    parent.find('.dropdown-toggle').trigger('click');
  });

  // events and custom functions to be implemented
  this.on('keyup.multiselect_checkbox_wrapper', '.dropdown-menu .select2-input', typeof options.onSearch === "function" ? function(e){
    options.dropdown.empty();
    // based on search term filtered list (root list)
    // show/hide caused performance issue in browser for large data set - so removing and adding dom based on search
    var filtered = _.filter(options.options, function(option){ return option.name.toLowerCase().indexOf(jQuery(e.target).val().toLowerCase()) !== -1 });

    if(filtered.length == 0){
      options.dropdown.append(jQuery('<div class="nomatch" />').text(I18n.t('js_translations.select2.no_matches_found')));
      return false;
    }

    options.onSearch(e, filtered);
  } : function(){});
  this.on('click.multiselect_checkbox_wrapper', '.btn-primary', typeof options.applyBtn === "function" ? function(e){ options.applyBtn(e) } : function(){});
  this.on('click.multiselect_checkbox_wrapper', '.btn-cancel', typeof options.cancelBtn === "function" ? function(e){ options.cancelBtn(e) } : function(){});
  this.on('change.multiselect_checkbox_wrapper', 'ul input', typeof options.onChecked === "function" ? function(e){ options.onChecked(e) } : function(){});
  this.on('click.multiselect_checkbox_wrapper', '[data-type="select_all"], [data-type="clear_all"]', typeof options.selectAllClear === "function" ? function(e){ options.selectAllClear(e) } : function(){});

  return this;
}
/**
 * 
 * @param {Jquery element} $element eg: $('#searchbar')
 * @param {Boolean} validator eg: searchquery.length > 0
 */
function toggleShowHide($element, validator) {
  if (validator) {
    $element.show();
  } else {
    $element.hide();
  }
}
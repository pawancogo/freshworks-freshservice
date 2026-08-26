var ItilUtil = {};
var clientFieldNames = ['location_id', 'department_ids', 'requester_group_ids', 'department_id', 'workspace_id', 'locations', 'departments', 'all_users', 'requesters', 'workspace_ids'];
/**
 * SessionStorage helper
 *
 * @type {Object}
 */
ItilUtil.sessionStorage = {
    get : function(k) 	 { var ss = window.sessionStorage; return ss && (k ? JSON.parse(ss.getItem(k)) : ss); },
    set : function(k, v) { var ss = window.sessionStorage; return ss && k && v && ss.setItem(k, ItilUtil.protoJSONStringify(v)); },
    remove: function(k)  { var ss = window.sessionStorage; return ss && (k ? ss.removeItem(k) : ss.clear()); }
};

/**
 * LocalStorage helper
 *
 * @type {Object}
 */
ItilUtil.localstorage = {
  get : function(k) 	 { var ls = window.localStorage; return ls && (k ? JSON.parse(ls.getItem(k)) : ls); },
  set : function(k, v) { var ls = window.localStorage; return ls && k && v && ls.setItem(k, ItilUtil.protoJSONStringify(v)); },
  remove: function(k)  { var ls = window.localStorage; return ls && (k ? ls.removeItem(k) : ls.clear()); }
};

/*
    -- Constants --
*/
ItilUtil.REGEX_EMAIL = /^((([a-z]|\d|[!#\$%&'\*\+\-\/=\?\^_`{\|}~]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])+(\.([a-z]|\d|[!#\$%&'\*\+\-\/=\?\^_`{\|}~]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])+)*)|((\x22)((((\x20|\x09)*(\x0d\x0a))?(\x20|\x09)+)?(([\x01-\x08\x0b\x0c\x0e-\x1f\x7f]|\x21|[\x23-\x5b]|[\x5d-\x7e]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(\\([\x01-\x09\x0b\x0c\x0d-\x7f]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF]))))*(((\x20|\x09)*(\x0d\x0a))?(\x20|\x09)+)?(\x22)))@((([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])([a-z]|\d|-|\.|_|~|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])*([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])))\.)+(([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])([a-z]|\d|-|\.|_|~|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])*([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])))\.?$/i;

// matches only email present in the text. Example: if text is given with requester name and email "Aaa bbb <Aaabbb@ccc.com>", it will match only the email in the text "Aaabbb@ccc.com".
ItilUtil.REGEX_REQUESTER_EMAIL = /(\b[-a-zA-Z0-9.'-_~!$&()*+;=:%+]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,15}\b)/;

//matches only vaild domain in the given email. Example: gmail.com is the valid domain in email abc@gmail.com.
ItilUtil.REGEX_EMAIL_DOMAIN = /^(?!:\/\/)(?!_)([a-zA-Z0-9-_]*[a-zA-Z0-9_]+\.)*(?!-)[a-zA-Z0-9-_]*[a-zA-Z0-9]+\.[a-zA-Z]{2,}?$/;

ItilUtil.isRTL = (jQuery('html').attr('dir') === "rtl")

ItilUtil.pageScrollTop = function(duration, animation) {
  setTimeout(function(){ jQuery("html, body").animate({ scrollTop: 0 }, (duration || 250), (animation || 'swing'));  }, 100);
};

ItilUtil.showHideElements = function(showEleIds, hideEleIds){
      if(showEleIds){
          jQuery(showEleIds).each(function(){
            jQuery(this).show();
          });
      }
      if(hideEleIds){
          jQuery(hideEleIds).each(function(){
              jQuery(this).hide();
          });
      }
};

ItilUtil.handleCommonAjaxErrorsHbs=function(errorCode){
    if(errorCode == '404') {
      window.location.href="/404"
    }
};

ItilUtil.generateUniqueId = function(chars,noSplChars) {
  var chars = chars || 5;
  var primary = '';
  var secondary = '';
  var resp = '';

  var text = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
  var special = "!@$%&*_";

  for (var i = 0; i < chars; i++){
    primary += text.charAt(Math.floor(Math.random() * text.length));
    secondary += text.charAt(Math.floor(Math.random() * text.length));
  }

  resp = noSplChars ? primary+secondary : primary+special.charAt(Math.floor(Math.random() * special.length))+secondary;

  return resp;
};

ItilUtil.isEllipsisActive = function(e){
    return e.offsetWidth < e.scrollWidth;
};

ItilUtil.strToBool = function(s){
  // will match only 'true' (regardless of capitalization) or '1' others all are falsy values
  regex=/^\s*(true|1)\s*$/i
  return regex.test(s);
}

ItilUtil.getMspSearchUrls = function(currentWorksaceId){
  var worspaceParam = Number(currentWorksaceId)!==1 ? `workspace_id=${currentWorksaceId}` : '';
  var MSP_SEARCHABLE_URLS = {
    agent: "/search/autocomplete/agents?q=",
    department_id: `/api/_/search/autocomplete/departments?${worspaceParam}&q=`,
    department_ids: `/api/_/search/autocomplete/departments?${worspaceParam}&q=`,
    reporting_manager_id: `/search/autocomplete/requesters?q=`,
    requester_id: "/search/autocomplete/requesters?q=",
    responder_id: "/search/autocomplete/itil_agents?q=",
    location_id : `/api/_/search/autocomplete/locations?${worspaceParam}&q=`,
    workspace_id: "/search/autocomplete/workspaces?state=active&q=",
    requester_group_ids: `/api/_/requester_groups/autocomplete?${worspaceParam}&q=`,
    requested_parent_catalog_item: '/search/autocomplete/catalog_items?q=',
    requested_parent_catalog_category: '/search/autocomplete/catalog_item_categories?q=',
    group_id: '/search/autocomplete/agent_groups?q=',
    owner_id : '/search/autocomplete/agents?q=',
  }
  return MSP_SEARCHABLE_URLS
}
ItilUtil.MSP_SEARCHABLE_FIELDS = ['agent','department_id','department_ids','reporting_manager_id','requester_id','responder_id','location_id','workspace_id','requester_group_ids','requested_parent_catalog_item','requested_parent_catalog_category','owner_id'];

ItilUtil.constructOptionsWithClientInfo = function (field, options, field_data) {
  var workspace = field.belongs_to_workspaces ? _.first(field.belongs_to_workspaces) : field.workspace;
  var clientName = workspace ? workspace.name : '';
  var clientId = workspace ? workspace.id : null;
  var displayName = field.name || field.value;
  var li = '';
  var fieldKey = (options.meta_data.lookupFields && options.meta_data.lookupFields[field_data.name]) || field_data.name;
  if(window.global_workspace) {
    if(clientFieldNames.includes(fieldKey)) {
      displayName = `<span class="client-name"> ${clientName && clientId !== options.globalWorkspaceId ?`<b>${displayName}</b> (${clientName})`: `${displayName}`}</span>`;
    }
  }

  if(clientName) {
    li += `<li name="${field.user_id || field.id}">${displayName}</li>`;	
  } else{
    li += `<li name="${field.user_id || field.id}" >${displayName}</li>`;
  }

  return li;
}

ItilUtil.getclientStatusAndName = function (options, row_data, val) {
  var clientState;
  var fieldKey = (options.meta_data.lookupFields && options.meta_data.lookupFields[row_data.name]) || row_data.name;
  var name ;
  if(clientFieldNames.includes(fieldKey) && options.meta_data && (options.meta_data.entity_data ? options.meta_data.entity_data[fieldKey] : options.meta_data[fieldKey])) {
    var fieldData = options.meta_data.entity_data[fieldKey][val];
    if(fieldData) {
      var workspace = fieldData.belongs_to_workspaces ? _.first(fieldData.belongs_to_workspaces) : fieldData.workspace;
      var clientName = workspace ? workspace.name : '';
      var nameLabel = fieldData['name'];
      var clientId = workspace ? workspace.id : null;
      clientState = workspace ? workspace.state: fieldData.state;
      name = (clientName && window.global_workspace && clientId !== options.globalWorkspaceId ? nameLabel + `(${clientName})` : nameLabel);
    }
  } else {
    name = options.meta_data[fieldKey][val];
  }

  return {name: name, clientState: clientState};
}

ItilUtil.handleDeactivatedClient = function (options, create_obj) {
  var type = create_obj.type;
  if (type === 'value' && window.global_workspace && create_obj.clientState==='inactive') {
    return `<i class="ficon-warning-circle deactivated-client tooltip" title="${I18n.t("js_translations.client_deactivated")}" aria-hidden="true"></i>`
  }
  return '';
}

ItilUtil.handleEllipsis = function(element_id){
  var elements = element_id ? jQuery(element_id).find("[data-ellipsis=true]") : jQuery("[data-ellipsis=true]");
  elements.each(function(){
   if(jQuery(this).is(':visible'))
   {
      var ele = jQuery(this)[0];
      var title = jQuery(ele).text();
      if(!jQuery(ele).attr("title"))
        jQuery(ele).attr("title", title);
      if(!ItilUtil.isEllipsisActive(ele)){
          jQuery(ele).removeAttr('title');
          if (ele._tippy) ele._tippy.destroy();
          jQuery(ele).css('overflow','visible');
      }
      else{
        if (!ele._tippy) {
          tippy(ele, { content: title });
        } else {
          ele._tippy.setContent(title);
        }
      }
   }
  });
};

ItilUtil.multiLineEllipsis = function(){
    // Multiline text truncation:  jQuery.ellpisis plugin
    jQuery('[data_trim_lines]').each(function(){
      var el = jQuery(this);
      el.ellipsis({ lines: parseInt(el.attr('data_trim_lines')), responsive: el.attr('responsive') || false });
    });
};


ItilUtil.dynamicVisibleEllipsis = function () {
  jQuery('[data-dynamic-ellipsis]').each(function () {
    var el = jQuery(this);
    el.ellipsis({
      lines: parseInt(el.get(0).dataset.dynamicTrimLines),
      responsive: el.attr('responsive') || false
    });
  });
};

ItilUtil.handleMainContentScript = function(){
  //Scripts to be executed in both pjax and normal cases.
  //Global calendar active case handling

  /*
    // * Commenting the following lines, as this will affect the fixed header
    // * Refer /public/javascripts/itil/top_nav_utils.js

      var basicHeight = jQuery('#wrap > .header').outerHeight() || 60;
      var basicHeight = 60;
      var totalHeight = jQuery(".inner-banner:visible")
          .get()
          .reduce(function(total,el){
              return total+ jQuery(el).outerHeight();
          }, basicHeight);

      totalHeight *= -1;
      jQuery('.top_nav_bg').css("margin-top",totalHeight+"px");

  */

  if(document.location.pathname  == "/itil/calendar"){
    jQuery('.calendar-icon-div').addClass('active');
  }
  else{
    jQuery('.calendar-icon-div').removeClass('active');
  }

};

ItilUtil.set_sidbar_height = function(){
  var _left_content,
      _margin;
    if(jQuery("#inner #Sidebar").length && jQuery("#inner #Pagearea").length){
      _left_content = jQuery("#inner .leftcontent").height(),
      _margin = parseInt(jQuery("#inner #Pagearea").css("margin-bottom"),10);
      jQuery("#inner #Sidebar").css("min-height",_left_content + _margin);
    }
}
ItilUtil.escapeSpecialChars = function(str){
    return str
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&apos;');
};
ItilUtil.unEscapeSpecialChars = function(str){
    return str
      .replace(/&amp;/g,'&')
      .replace(/&lt;/g,'<')
      .replace(/&gt;/g,'>')
      .replace(/&quot;/g,'"')
      .replace(/&apos;/g,"'");
};
ItilUtil.sanitizeHTML = function (str) {
  //Removing inline JS events like onclick, onload
  return str.replace(/\bon\w+=\S/, "")
};

// Audit logs: sanitize content while preserving a small safe HTML subset.
// Single source of truth for allowlisted tags/attrs (used by audit logs table + details).
ItilUtil.sanitiseAuditLogContent = function(val) {
  if (val == null) return '';
  var str = String(val);
  if (typeof DOMPurify !== 'undefined' && typeof DOMPurify.sanitize === 'function') {
    return DOMPurify.sanitize(str, {
      ALLOWED_TAGS: ['div', 'p', 'span', 'b', 'strong', 'i', 'em', 'u', 'br', 'ul', 'ol', 'li'],
      ALLOWED_ATTR: ['class'],
      FORBID_ATTR: ['style']
    });
  }
  if (typeof escapeHtml === 'function') {
    return escapeHtml(str);
  }
  var div = document.createElement('div');
  div.textContent = str;
  return div.innerHTML;
};

ItilUtil.getURLParamsObject = function(url){
  var query = url.substring( url.indexOf('?') + 1 );
  var params = {};
  var vars = query.split('&');
  for (var i = 0; i < vars.length; i++) {
    var pair = vars[i].split('=');
    params[pair[0]] = decodeURIComponent(pair[1]);
  }
  return params;
}

ItilUtil.number_with_precision = function(value, decimals) {
    return Number(Math.round(value +'e'+ decimals) +'e-'+ decimals).toFixed(decimals);
}

ItilUtil.validateMultiValueField = function(form){
    if(form.find(".multi_value_field li.search_field_item:only-child").length == 1)
    {
      form.find('li input').addClass("required");
    }
    else
    {
      form.find('li input').removeClass("required");
      form.find('.multi_value_field input[type="hidden"]').addClass("multiemail_field");
    }
};

ItilUtil.handleErrForMultiValField = function(form){
    jQuery(form).validate({
      onfocusout: false,
      errorPlacement: function(error, element){
        if(element.parents('ul.multi_value_field').length == 1){
          if(element.parents('ul.multi_value_field').find('li').length == 1){
            error.insertAfter(element.parents("ul.multi_value_field"));
            return false;
          }

          error.insertAfter(element.parents("ul.multi_value_field"));
          if(jQuery(".email_container label.error").length > 1){
            jQuery(element.parents('.email_container').find('label.error')).remove();
            var label = jQuery("<label class='error'>").html("One or more email addresses are invalid.");
            element.parents('.email_container').append(label);
            return false;
          }
        }
        else{
          error.insertAfter(element);
        }
      }
    });
};

ItilUtil.showFDPrompt = function(srcElement){
  var $srcElement = jQuery(srcElement);
  var msg = $srcElement.attr('freshdialog-confirm'),
  title = $srcElement.attr('data-title'),
  target_id = $srcElement.attr('data-targetid'),
  submit_label = $srcElement.attr('data-submit_label') || "Confirm",
  cancel_label = $srcElement.attr('data-cancel_label') || "Cancel";

  var element = jQuery('[data-target=#'+ target_id +']');
  if(element.length != 0){
    element.click();
  }
  else{
    // TODO [CLEANUP_CLASSIC_UI]: Remove data-width from rel="freshdialog" below
    var alert_link = jQuery("<a>").attr({"rel": "freshdialog", title: title,
      "data-target":  "#"+target_id, "data-width":"500px", "data-classes":"freshdialog-alert modal-medium",
      'data-submit-label': submit_label, 'data-close-label' : cancel_label, "data-close-on-submit":true
    }).hide().appendTo('body');
    var alert_div = jQuery('<div>').attr('id', target_id).html(msg).hide().appendTo('body');
    alert_link.click();
  }

  jQuery(document).on('click', '#'+target_id + ' [data-submit]', function(){
      $srcElement.next().click();
  });
};

ItilUtil.AttachFreshDialogPrompts = function(){
//Code added for creating confirm
  jQuery('[freshdialog-confirm]').each(function(index, item){
      var clone = jQuery(item).clone();
      clone.removeAttr("freshdialog-confirm");
      jQuery(item).removeAttr("onclick").after(clone.hide());
      jQuery(item).click(function(e){
        e.preventDefault();
        ItilUtil.showFDPrompt(item);
        e.stopPropagation();
      });
  });
};

ItilUtil.getFormattedQuarterDate = function(time){
  var quarter_obj = {1: 'Jan - Mar', 2: 'Apr - Jun', 3: 'Jul - Sep', 4: 'Oct - Dec'};
  return quarter_obj[moment(time).quarter()] + ", " + moment(time).format("YYYY");
};

ItilUtil.JSON_stringify = JSON.stringify;

// JSON.stringify fix while using array to stringify
ItilUtil.initJsonFix = function(){
  if (window.Prototype) {
    // this.jsonFixInProgress = true;
    this.json_stringify = JSON.stringify;
    this.array_tojson = Array.prototype.toJSON;
    delete Array.prototype.toJSON;
  }
};

ItilUtil.jsonFix = function(){
  var self = this;
  JSON.stringify = function (value) {
    var array_tojson = Array.prototype.toJSON;
    value = self.json_stringify.apply(this, arguments);
    return value;
  };
};

ItilUtil.resetJsonFix = function(){
  JSON.stringify = this.json_stringify;
  if(this.array_tojson === undefined) {
    delete Array.prototype.toJSON;
  }
  else {
    Array.prototype.toJSON = this.array_tojson;
  }
  // this.jsonFixInProgress = false;
};

ItilUtil.jsonStringifyWrapper = function() {
  return JSON.stringify.apply(this, arguments);
}

ItilUtil.protoJSONStringify = function() {
  var temp;
  Array.prototype.toJSON = Array.prototype.fs_toJSON;
  temp = JSON.stringify.apply(this, arguments);
  delete Array.prototype.toJSON;
  return temp;
}

// Invert the keys and values of an object.
_.mixin({
	invert: function (obj) {
		var result = {};
		var keys = _.keys(obj);
		for (var i = 0, length = keys.length; i < length; i++) {
			result[obj[keys[i]]] = keys[i];
		}
		return result;
	}
});

//Function to copy text (Copy button)
ItilUtil.copyContent = function(elementId){
  var $temp = jQuery("<input type='text'>");
  jQuery("body").append($temp);
  $temp.val(jQuery('#'+elementId).text() || jQuery('#'+elementId).val()).select();
  document.execCommand("copy");
  $temp.remove();
}

ItilUtil.copyInputContent = function(inputSelector){
  jQuery(inputSelector).select();
  document.execCommand('copy');
  document.getSelection().removeAllRanges();
}

/**
 * This method allows for copy to clipboard functionality
 * The 'selector' param should be the id of the element.
 * The element should have the following for the copy to work
 * 1.) data-original-title set as 'Copy'
 * 2.) 'tooltip' class added
 * @param {*} selector 
 */
ItilUtil.copyToClipboard = function (selector) {
  var element = jQuery(selector);
  var text = element.attr('data-clipboard-text');
  var tooltipText = element.attr('data-original-title');

  if ('clipboard' in navigator) {
    navigator.clipboard.writeText(text);
  } else {
    var tempEle = document.createElement('input');
    tempEle.value = text;
    document.body.appendChild(tempEle);
    tempEle.select();
    document.execCommand('copy');
    document.body.removeChild(tempEle);
  }

  if (element[0]._tippy) {
    element[0]._tippy.setContent(I18n.t('js_translations.common.copied'));
    element[0]._tippy.show();
  }


  jQuery(document).on('mouseout', selector, function () {
    var element = jQuery(this);
    setTimeout(function() {
      if (element[0]._tippy) {
        element[0]._tippy.setContent(tooltipText);
      }
      jQuery(document).off('mouseout', selector);
    }, 1000);
  });
};

/**
 * Flash message helper
 *
 * @param msg: message text
 * @param el:(optional): html element to display the message on.
 */
ItilUtil.flashMsg = function (_msg, _el, _timeout) {
	toastr.success(_msg, '', {timeOut: _timeout});
  /*var el = _el || "#noticeajax";
	jQuery(el).text(_msg).show();
	closeableFlash(el, _timeout);
	!_el && jQuery("html, body").animate({ scrollTop: 0 }, "slow");*/
};

ItilUtil.showToastr = function (msg,type,timer,isNoFade,title,target){
  var _timer = isNoFade ? 0 : (timer || 5000);
  var type = type || 'success';

  toastr[type](msg, title || '', { timeOut: _timer, target: target });
}

ItilUtil.createUrl = function () {
	var url = "";
	if(arguments.length > 0) {
		_.each(arguments, function (argument) {
			if(argument !== "?") {
				url = url.concat("/", argument);
			} else {
				url += "?";
			}
		});
	}
	return url;
};

ItilUtil.KEYS = {
    TAB       : 9,
    ENTER     : 13,
    ESC       : 27,
    BACKSPACE : 8,
    UP        : 38,
    DOWN      : 40,
    LEFT      : 37,
    RIGHT     : 39,
};

ItilUtil.isEnterKeyEvent = function(e) {
    return (e.which || e.keyCode) === ItilUtil.KEYS.ENTER && !e.shiftKey;
};

ItilUtil.getCSRFToken = function(){
   return jQuery("meta[name='csrf-token']").attr("content");
}

ItilUtil.isITWorkspaceType = function(workspace = {}) {
  if(!workspace) return false; // if workspace is null object
  if(workspace.template_type === 'blank_template' && workspace.preferences && workspace.preferences.business_function)
    return workspace.preferences.business_function === 'it';
  return workspace.template_type === 'it';
}

jQuery(function($){
  var agent_select = null;
  function toggleText(){
    if ($("[rel=agent_list] li").length > 0) {
      $("[rel=agent_list] div.info").hide();
    }else{
      $("[rel=agent_list] div.info").show();
    }
  }
  originalAgents = $A();
  $('#inActive_list li').each(function(){
    originalAgents.push(this.getAttribute("agent_id"));
  });
  function removeUser(element){
    agentName   = element.getAttribute("agent_name");
    agentID     = element.getAttribute("agent_id");
    agentThumb  = element.getAttribute("agent_thumb");
    $("#All_Agents").show();
  }

  agent_select = $('select#cab_escalate_to').get(0);

  $(document).on("click", "[rel=agent_list] li a.control", function(ev){
      removeUser(this.parentNode);
      $(this.parentNode)
        .remove();
      toggleText();
    });

  $("#cab_form").submit(function(ev){
    activeAgents = $A();
    $("ul#Active_list li").each(function(index, item){
      activeAgents.push(item.getAttribute("agent_id"));
    });
    activeAgents.each(function(i){
      if(originalAgents.indexOf(i) != -1){
        activeAgents.splice(activeAgents.indexOf(i), 1);
        originalAgents.splice(originalAgents.indexOf(i), 1);
      }
    });
    $("ul#inActive_list li").each(function(index, item){
      if(originalAgents.indexOf(item.getAttribute("agent_id")) != -1)
        originalAgents.splice(originalAgents.indexOf(item.getAttribute("agent_id")), 1);
    });
  });

  toggleText();

  $(document).on('mouseover mouseout', "#Active_list li", function(event) {
    if (event.type == 'mouseover') {
      $(this).find(".button").show();
    } else {
      $(this).find(".button").hide();
    }
  });

  //fetch service owners list and render it
  function getServiceOwnersList() {
    $.ajax({
      url: "/itil/get_service_owners/" + $("#change_id").val(),
      data: { "type": "itil_change" },
      type: "GET",
      dataType: "JSON"
    }).done(function (result) {
      $('#owner_member_list').empty();
      if(result.length == 0) {
        $('#req_for_approval_options').find('li:last-child').addClass('disabled');
        show_or_hide_approval_type_dropdown('#owner_member_list .ownermember', '.owner-approval-type', '#owner_approval_type');
      } else {
        $('#req_for_approval_options').find('li:last-child').removeClass('disabled');
        $('#owner_member_list').append($('<div class="owner_select_all" id="owner_select_all"><input type="checkbox" id="select_all_owner" /><label for"select_all_owner"><b>' + I18n.t("js_translations.components.multiselect_checkbox.select_all") + '</b></label></div>'));
        for(var i=0; i < result.length; i++) {
          var member_html = $('<div class="ownermember"><input type="checkbox" id="ownermember_'+ result[i]["id"] +'" name="ownermember" value="' + result[i]["id"] +'" /><label for="ownermember_'+result[i]["id"]+'">'+ result[i]["name"] +'</label></div>');
          if(!result[i]["selected"]){
            member_html.find("input").attr("checked", "true");
          }
          $('#owner_member_list').append(member_html);
        }
        selectAllState('#owner_member_list .ownermember', '#owner_select_all');
        show_or_hide_approval_type_dropdown('#owner_member_list .ownermember', '.owner-approval-type', '#owner_approval_type');
      }
      disable_send("#owner_member_list .ownermember", "#owner_submit");
    });
  }

  //this selector is defined in changes/show.html.erb
  $('body').on("click.add_cab", '#itil_add_cab', function(e) {
    e.preventDefault();
    var id = e.target.id;
    if(id == 'cab_approval') {
      $('.add_cab').show();
      $(this).hide();
    } else if(id == 'owner_of_impacted_services') {
      $('.owner_of_impacted_services').show();
      $(this).hide();
    } else {
      getServiceOwnersList();
    }
  });

  $('body').on('change.cab_groups', '#cab_groups', function(){
    if ($(this).find(":selected").index() == 0){
      $('#cab_member_list').empty().text("You have not selected a CAB.");
      $('#cab_buttons').addClass("hide");
      show_or_hide_approval_type_dropdown('#cab_member_list .cabmember', '.cab-approval-type', '#approval_type');
    }else{
      var member_names = [];
      var member_ids = [];
      var groupId = $('#cab_groups').val();
      var cabMembers = $.ajax({
                         url: "/itil/get_group_members/" + $("#change_id").val(),
                         data:{
                          "cab_id": groupId,
                          "type": "itil_change"
                         },
                         type: "GET",
                         dataType: "JSON"
                       });
      cabMembers.done(function(result) {
        $('#cab_member_list').empty();
        if(result.length == 0){
          $('#cab_member_list').html("No Agents available");
          $('#cab_buttons').addClass("hide");
          show_or_hide_approval_type_dropdown('#cab_member_list .cabmember', '.cab-approval-type', '#approval_type');
        }
        else{
          $('#cab_member_list').append($('<div class="cab_select_all" id="cab_select_all"><input type="checkbox" id="select_all_cab" /><label for"select_all_cab"><b>' + I18n.t("js_translations.components.multiselect_checkbox.select_all") + '</b></label></div>'));
          for(var i=0; i < result.length; i++) {
            var member_html = $('<div class="cabmember"><input type="checkbox" id="cabmember_'+ result[i]["id"] +'" name="cabmember" value="' + result[i]["id"] +'" /><label for="cabmember_'+result[i]["id"]+'">'+ result[i]["name"] +'</label></div>');
            if(!result[i]["selected"]){
              member_html.find("input").attr("checked", "true");
            }
            $('#cab_member_list').append(member_html);
          }
          selectAllState('#cab_member_list .cabmember', '#cab_select_all');
          $('#cab_buttons').removeClass("hide");
          show_or_hide_approval_type_dropdown('#cab_member_list .cabmember', '.cab-approval-type', '#approval_type');
        }
        disable_send("#cab_member_list .cabmember", "#cab_submit");
      });
    }
  });

  $(document).on("click", "#cab_member_list .cabmember input[type='checkbox']", function(){
    disable_send("#cab_member_list .cabmember", "#cab_submit");
    show_or_hide_approval_type_dropdown('#cab_member_list .cabmember', '.cab-approval-type', '#approval_type');
    selectAllState('#cab_member_list .cabmember', '#cab_select_all');
  });

  $(document).on("click", "#owner_member_list .ownermember input[type='checkbox']", function(){
    disable_send("#owner_member_list .ownermember", "#owner_submit");
    show_or_hide_approval_type_dropdown('#owner_member_list .ownermember', '.owner-approval-type', '#owner_approval_type');
    selectAllState('#owner_member_list .ownermember', '#owner_select_all');
  });

  jQuery(document).on('click', "#cab_select_all input", function () {
    var button_check = $(this).prop("checked");
    $.each($("#cab_member_list .cabmember").find('input'), function (_, val) {
      $(val).prop("checked", button_check);
      disable_send("#cab_member_list .cabmember", "#cab_submit");
    });
    show_or_hide_approval_type_dropdown('#cab_member_list .cabmember', '.cab-approval-type', '#approval_type');
  });

  jQuery(document).on('click', "#owner_select_all input", function () {
    var button_check = $(this).prop("checked");
    $.each($("#owner_member_list .ownermember").find('input'), function (_, val) {
      $(val).prop("checked", button_check);
      disable_send("#owner_member_list .ownermember", "#owner_submit");
    });
    show_or_hide_approval_type_dropdown('#owner_member_list .ownermember', '.owner-approval-type', '#owner_approval_type');
  });

  function selectAllState(memberListElm, selectAllElm) {
    var selected_users = $(memberListElm + " input:checked");
    var select_all  = jQuery(selectAllElm).find("input");
    if ($(memberListElm+ " input").length === selected_users.length) {
      $(select_all).prop("indeterminate", false);
      $(select_all).prop("checked", true);
    } else if (selected_users.length===0) {
      $(select_all).prop("indeterminate", false);
      $(select_all).prop("checked", false);
    } else {
      $(select_all).prop("checked", true);
      select_all.prop("indeterminate", true);
    }
  }

  function selectApprovalType(approvalTypeID) {
    state = jQuery("#approval_status").val();
    if(new_level_state.indexOf(state) != -1) {
      jQuery(approvalTypeID).val('').trigger('change');
    } else {
      jQuery(approvalTypeID).val(jQuery('#curr_approval_type').val()).trigger('change');
    }
  }

  function show_or_hide_approval_type_dropdown(memberListElm, approvalTypeElm, approvalTypeID) {
    var selected_users = $(memberListElm + ' input:checked');
    var triggerable_level = jQuery("#triggerable_level").val();
    var sent_approvals = jQuery('.approval_level[data-level="'+triggerable_level+'"]').find('.member-details[data-status!='+cancelled+']')
    if (  (selected_users.length == 0) || ( (selected_users.length <= 1) && (sent_approvals.length == 0 ) ) || (selected_users.length == 1) && (sent_approvals.length == 1 ) && ((selected_users.val()) == (sent_approvals.attr("data-id"))) ) {
        selectApprovalType(approvalTypeID);
        $(approvalTypeElm).addClass('hide');
    }
    else if ( (selected_users.length > 1) || (sent_approvals.length > 0 ) ) {
        $(approvalTypeElm).removeClass('hide');
    }
  }

  var disable_send = function(memberListElm, submitElm){
    if($(memberListElm+ ' input:checked').length > 0){
      $(submitElm).removeAttr("disabled");
    }else{
      $(submitElm).attr("disabled", "true");
    }
  }

  var formatPriority = function(item) {
      return "<i class='priority_block priority_color_" + item.id + "'></i>" + item.text;
  }

  var escapePriority = function (markup) {
  if (markup && typeof(markup) === "string") {
    return markup.replace(/&/g, "&amp;");
  }
    return markup;
  }
  var defaultSelect2Format = function(item) {
    return item.text.fs_escapeHTML();
  }
  var formatTag = function(item) {
    return item.value;
  }

  //$('.itil_new_form select, #solution_article_folder_id, #email_config_group_id, #cab_escalate_to, #user_time_zone, #user_language, #new_folder_id, #widget_select, #admin-account-rebraning-page select, .new_itil_change select, #solution_folder_visibility').select2({


  $(document).on("change", 'input[type=file]', function(){

      if($('.attachments').length === 0)
      {
          $(".filename").text($(this).val());
      }
      else
      {
          var attachmentLen = $('.attachments .item').length;
          $(".filename").text(attachmentLen + I18n.t('js_translations.multifile_attachments.files_selected'));
      }
      if($(this).attr('id') == "csvfile"){
        var ext = $(this).val().split('.').pop();
        if(ext != "csv"){
           $(".filename").text(I18n.t('js_translations.invalid_file')).css('color', "red");
           $("#csvfile").closest('form').find("input[type='submit']").attr("disabled", "disabled");
        }
        else{
          $(".filename").css('color','#777777');
          $("#csvfile").closest('form').find("input[type='submit']").removeAttr("disabled");
        }
      }
  });

  $.validator.addMethod("required_file", function(value, element) {
        if(value === ""){
          $(".filename").text("This field is required").css('color', "red");
        }
        return value !== "";
  }, "");

  $.validator.addMethod("multiemail_field", function(value, element){
       if (this.optional(element)) // return true on optional element
         return true;
       var regExp = /\<([^)]+)\>/;

       var emails = value.split( new RegExp( "\\s*,\\s*", "gi" ) );
       valid = true;
       $.each(emails, function(i, email){
          var matches = regExp.exec(email);
          if(matches)
            email = matches[1]
          valid=/^((([a-z]|\d|[!#\$%&'\*\+\-\/=\?\^_`{\|}~]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])+(\.([a-z]|\d|[!#\$%&'\*\+\-\/=\?\^_`{\|}~]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])+)*)|((\x22)((((\x20|\x09)*(\x0d\x0a))?(\x20|\x09)+)?(([\x01-\x08\x0b\x0c\x0e-\x1f\x7f]|\x21|[\x23-\x5b]|[\x5d-\x7e]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(\\([\x01-\x09\x0b\x0c\x0d-\x7f]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF]))))*(((\x20|\x09)*(\x0d\x0a))?(\x20|\x09)+)?(\x22)))@((([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])([a-z]|\d|-|\.|_|~|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])*([a-z]|\d|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])))\.)+(([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])|(([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])([a-z]|\d|-|\.|_|~|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])*([a-z]|[\u00A0-\uD7FF\uF900-\uFDCF\uFDF0-\uFFEF])))\.?$/i.test(email);
          if(!valid) return false
       });
       return valid;
  }, 'One or more email addresses are invalid.');

  load_agent_for_group = function(module, element, blank_val){
    var g_spinner = '<div id="g_spinner" class="loading-small loading-right"></div>';
    var blank_value = blank_val || "...",
        data_hash = {workspace_id: $('#'+module+'_workspace_id').val() || '1' };
    var url = '/helpdesk/commons/group_agents/'+element.value+"?blank_value="+blank_value;

    $('.new_'+module+' .default_agent').append(g_spinner);
      $.ajax({
        type:        'GET',
        url:         url,
        data:        data_hash,
        contentType: 'application/text',
        success:     function(data){
                        $('#'+module+'_owner_id').html(data);
                        $('.new_'+module+' .default_agent select').html(data).trigger('change');
                        $('.new_'+module+' .default_agent').find('#g_spinner').remove();
                     }
      });
  }

  load_group_for_workspace = function(module, element, blank_val){
    var g_spinner = '<div id="g_spinner" class="loading-small loading-right"></div>',
        blank_value = blank_val || "...",
        groupField = $('#'+module+'_group_id'),
        url = '/helpdesk/commons/workspace_groups/'+element.value+"?blank_value="+blank_value;

    $('.new_'+module+' .default_group').append(g_spinner);
      $.ajax({
        type:        'GET',
        url:         url,
        contentType: 'application/text',
        success:     function(data){
                        groupField.html(data);
                        $('.new_'+module+' .default_group select').html(data).trigger('change');
                        $('.new_'+module+' .default_group').find('#g_spinner').remove();
                     }
      });
  }


  var scrollToElement = function(elem) {
    $.scrollTo(elem);
  }


  populate_department = function(user_id, object){
    if (object == undefined) { object = "helpdesk_ticket"; }
    jQuery.ajax({
      url: "/itil/departments/user_departments",
      data: { id: user_id },
      dataType: "json",
      success: function(data){
        var deptId = "#"+ object +"_department_id";
        var $department = (jQuery("#sidepanel-createticket-content").length > 0) ? jQuery("#sidepanel-createticket-content "+deptId) : jQuery(deptId);
        $department.select2({minimumResultsForSearch: 10, dropdownOffset: true}).select2("val", data[0].id).trigger('change');
      }
    });
  };

  populate_department_autocomplete = function(user_id, object) {
    jQuery.ajax({
              url: "/itil/departments/user_departments",
              data: {
                id: user_id
              },
              dataType: "json",
              success: function(data){
                var department = jQuery("#"+object+"_department_id");
                if(data[0].name==="...") {
                  data[0].name = ""
                }
                department.select2("data", {id: data[0].id, name: data[0].name}).trigger('change');
              }
            })
  }

  escape_tags = function(element){
    return element.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;')
  }

  change_dynamic_sections = function(context, editable, ticketCustomLookupFlag){
    var id, selected = jQuery(context).find(':selected');
    if (selected.length > 0) id = selected.data().id;
    var nextElement = jQuery(context).closest('li').next();
    nextElement.find('ul.ticket_section').remove();
    var textarea = nextElement.find('textarea#picklist_section_'+id);
    var element = textarea.parent();

    if(element.length != 0) {
      element.append(textarea.val().replace(new RegExp('&lt', 'g'), '<').replace(new RegExp('&gt', 'g'), '>'));
    }

    if(editable == false){
      element.find('.ticket_section').find(':input').attr('disabled', 'disabled');
    }
    jQuery('.ticket_section').find('select').select2({minimumResultsForSearch: 10, dropdownOffset: true});

    if(window.LookupUtils){
        LookupUtils.lookupAutocompleteChoices(ticketCustomLookupFlag);
    }
    else{
      $LAB.script(LAB_URL_LIST['lookup_utils']).wait(function(){
        LookupUtils.lookupAutocompleteChoices();
      });
    }
  }

  showSandboxNotice = function(){
    if(jQuery('.prod-sandbox-notice') != undefined){
      var sandboxNotice = ['/itil/requesters/filter/all', '/itil/requesters/filter/verified', '/itil/requesters/filter/unverified', '/itil/requesters/filter/deleted', '/itil/requesters/filter/blocked', '/agents/filter/occasional', '/agents/filter/active', '/admin/user_fields', '/agents', '/admin/agent_groups', '/groups', '/itil/cabs', "/admin/roles", "/itil/departments", "/admin/department_fields", "/catalog/items", "/itil/templates/form_fields", "/admin/automators", "/admin/change_management", "/admin/business_calendars", "/helpdesk/sla_policies", "/cmdb/locations", "/a/admin/custom_objects", "/a/admin/document-templates", "/admin/closure_rules", "admin/credentials", "/cmdb/relationship_types", "/a/admin/roles", "/admin/form_fields/ticket", "/admin/form_fields/problem", "/admin/form_fields/release", "/admin/form_fields/change", "/admin/business_rules", "/admin/supervisor_rules", "/admin/application_fields", "/admin/vendor_fields", "/admin/purchase_order_fields", '/admin/email_notifications'];
        var splitPath = location.pathname.split("/");
        if(splitPath[1] == 'ws'){
          var currentPath = "/" + splitPath.splice(3, splitPath.length).join('/');
        }else{
          var currentPath = location.pathname;
        }
        jQuery('.prod-sandbox-notice').toggleClass('hide',(sandboxNotice.indexOf(currentPath) == -1));
    }
  }

  $(document).ready(function(){
    jQuery.extend(jQuery.validator.messages, {url: "Please enter a valid URL. Ex. 'http://example.com'"});
    var select2Enable = true;
    var noSelectArray = new Array('observer_rules', 'va_rules', 'supervisor_rules', 'automations','calendar','announcement','contract_type_fields' ,'catalog/items/' ,'cmdb/applications', 'cmdb/items/', 'ci_type_fields');
    for(i=0;i<noSelectArray.length;i++){
      if(location.pathname.indexOf(noSelectArray[i]) === -1)
        continue;
      else
        select2Enable = false;
    }
    if(select2Enable){
      $('select').select2({
        minimumResultsForSearch: 10,
        dropdownOffset: true
      });
    }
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

    $('.datepair.date').livequery('.datepair.date', function(){
         var $this = $(this),
         calendarOptions = {
          'dateFormat': getDateFormat("form_datepicker"),
          'autoclose': true,
          'prevText': "",
          'nextText': ""
        };
       if(!$this.hasClass("itil_default_date")){
          calendarOptions.yearRange = $this.hasClass("default-asset-eol") ? "1900:+300" : "1900:+10";
          calendarOptions.afterShow = function(ele, inst) {
            $(inst.dpDiv).find("select.ui-datepicker-month").select2({
              minimumResultsForSearch: -1,
              formatNoMatches: function() {
                return I18n.t('js_translations.select2.no_matches');
              }
            });
            $(inst.dpDiv).find(" select.ui-datepicker-year").select2({
              dropdownCssClass: 'select2-no-icon',
              formatNoMatches: function() {
                return I18n.t('js_translations.select2.no_matches');
              }
            });
          };
        }
        $this.datepicker(calendarOptions);

        if ($this.hasClass('start') || $this.hasClass('end')) {
          $this.on('changeDate change', doDatepair);
      }
        $this.attr('readonly',true);
    });

    $('.datepair.time').livequery('.datepair.time', function(){
        var $this = $(this);

        if($this.data("step"))
        {
          $this.timepicker({
            "step": $this.data("step").toString()
          });
        }
        else{
          $this.timepicker();
        }

        if ($this.hasClass('start') || $this.hasClass('end')) {
          $this.on('changeTime change', doDatepair);
        }

        if ($this.hasClass('end')) {
          $this.on('focus', function(){$('.ui-timepicker-with-duration').scrollTop(0);});
        }
    });

    // adding custom time input options, user can selecect/enter any time value
      $('.datepair.time_input').livequery('.datepair.time_input', function(){
          $(this).timepickerinput().on("timeFormatError timeRangeError changeTime", function (event) {
             $(this)[event.type === "changeTime" ? "removeClass" : "addClass"]("error");
          });
      });

    $(".pagearea").on('ajax:beforeSend', '.pjax-pagination a', function(evt, xhr, settings){
      loading_target = evt.target.getAttribute("data-loading-target");
      if(loading_target) {
        loading_box('#'+ loading_target);
      }
    }).on('ajax:success', '.pjax-pagination a', function(evt, data, status, xhr){
      target_element = evt.target.getAttribute("data-element");
      $('#'+ target_element).html(data);
    });

    jQuery("#notification-icon").on('ajax:beforeSend', function(evt, xhr, settings){
      loaded = jQuery("#product_notify_header #popoverContent").length > 0
      if(loaded) {
        return false;
      } else {
        $("#notification-icon").addClass("hide");
        $("#product_notify_header .sloading").removeClass("hide");
      }
    }).on('ajax:success', function(evt, data, status, xhr){
      $("#product_notify_header .sloading").addClass("hide");
      $("#notification-icon").removeClass("hide");
      $("#product_notify_header").append(data);
      jQuery("#notification-icon").trigger('click');
    });

    $.validator.addMethod("date", function(value, element) {
      return this.optional( element ) || !!value;
    }, "This field is required.");
    $.validator.addClassRules("date", { date: true });

    $.validator.addMethod("datepair", function(value, element) {
      if(jQuery(element).siblings(".datepair").length == 0)
        return true;
      if(value)
        return !!jQuery(element).siblings(".datepair").val();
      else
        return !jQuery(element).siblings(".datepair").val();
    }, "This field is required.");  //this message is different on portal. Show pages space limitation
    $.validator.addClassRules("datepair", { datepair: true });

    $(document).on('change', '.datepair', function(){
      var elm = $(this);
      elm.blur();
      if(elm.val()!='' || (elm.siblings('input').length > 0 && elm.siblings('input').val()!='')){
        elm.siblings('.clear_date_time').addClass('active');
      }
      else{
        elm.siblings('.clear_date_time').removeClass('active');
      }
    });

    $('body').on('change', '.date-input-field', function(){
      var elm = $(this);
      elm.siblings('.clear-date').toggleClass('active',  elm.val() !== '');
    });

    jQuery('img').each(function(){
      var src = jQuery(this).attr('src');
      if(src && src.indexOf('file:///') != -1){
          jQuery(this).hide();
      }
    });
    jQuery.validator.prototype.checkForm = function () {
          //Overriden to handle validation for elements with same names inside a form
          this.prepareForm();
          for (var i = 0, elements = (this.currentElements = this.elements()); elements[i]; i++) {
              if (this.findByName(elements[i].name).length != undefined && this.findByName(elements[i].name).length > 1) {
                  for (var cnt = 0; cnt < this.findByName(elements[i].name).length; cnt++) {
                      this.check(this.findByName(elements[i].name)[cnt]);
                  }
              } else {
                  this.check(elements[i]);
              }
          }
          return this.valid();
    }

      ItilUtil.AttachFreshDialogPrompts();
      ItilUtil.handleEllipsis();
      ItilUtil.multiLineEllipsis();
      showSandboxNotice();
    // for delegate header message
    jQuery('.delegate-header').on('ajax:success', function(evt, xhr, status){
      jQuery(this).hide();
      post_delete();
    });

    (function() {
      var timer, activeMenu;
      // Collapsed side nav (#fs-side-nav): set submenu vertical placement (Bootstrap .dropup) from viewport space.
      function syncSideNavSubmenuPosition(el) {
        try {
          if (!(el && el.length)) return;
          if (jQuery(".top_nav_bg.expanded").length) { el.removeClass("dropup"); return; }
          if (el.hasClass("new_more_li")) { el.removeClass("dropup"); return; }
          var menu = el.children("ul.dropdown-menu");
          if (!menu.length || !menu.is(":visible")) { el.removeClass("dropup"); return; }
          var bottom = el[0].getBoundingClientRect().bottom;
          el.toggleClass("dropup", menu.outerHeight() + 16 > window.innerHeight - bottom);
        } catch (e) {}
      }
      var toggleMenuHiddenState = function(jqueryElem, canRemove, eventData) {
            eventData = eventData || {};
            var updateStyles = function(elem, isRemove) {
              $(elem).find('> [role="menuitem"]').attr("aria-expanded", !isRemove);
              $(elem).find('[role="menu"]').attr("aria-expanded", !isRemove);
              if (isRemove) {
                elem.removeClass("hover-cls dropup").find(".dropdown-menu").hide();
                elem.find("li.new_nav_li").removeClass("hover-cls dropup");
              } else {
                elem.removeClass("dropup").addClass("hover-cls").find(".dropdown-menu").show();
                requestAnimationFrame(function () { syncSideNavSubmenuPosition(elem); });
              }
            }

            if(jQuery(".top_nav_bg.expanded").length === 0) {
              if(timer) {
                clearTimeout(timer);
              }

              if (canRemove) {
                activeMenu = jqueryElem;

                if (eventData.isClickEvent) {
                  // In case of click event we can immediately close the menu
                  updateStyles(jqueryElem, true);
                } else {
                  timer = setTimeout(() => {
                    updateStyles(jqueryElem, true);
                  }, 300);
                }
              } else {
                // Add case
                if(activeMenu) {
                  updateStyles(activeMenu, true);
                  activeMenu = null;
                }
                updateStyles(jqueryElem, false);
              }
            }
          }

          /* side nav hover; .new_more_li is driven by responsiveNavbar */
          jQuery('.top_nav_bg').on("mouseenter", ".new_nav_li:not(.new_more_li)", function() {
            toggleMenuHiddenState(jQuery(this), false);
          }).on("mouseleave", ".new_nav_li:not(.new_more_li)", function(evt, eventData){
            toggleMenuHiddenState(jQuery(this), true, eventData);
          });
      })();


    jQuery(".fc-global-widget-icon").off('click').on('click',function() {
      jQuery(this).find("a").toggleClass('active');
  });



    jQuery(".new_nav_li li a").off("click.triggerMouseMovement").on("click.triggerMouseMovement", function(){
      var eventName = jQuery(this.parentElement).hasClass('open') ? 'mouseenter' : 'mouseleave';
      jQuery(".new_nav_li").trigger('mouseleave', { isClickEvent: true });
      jQuery(this.parentElement).trigger(eventName, { isClickEvent : true });
    });
    // page reload set active for grouped menu
    var active_li = jQuery('.header-tabs').find('li.active').not('.new_nav_li');
    jQuery('.header-tabs [role="menuitem"][aria-current="true"]').attr('aria-current', false);
    jQuery(active_li).find('a[role="menuitem"]:eq(0)').attr('aria-current', true);
    if(active_li.parents('li').is('.new_nav_li')){
      active_li.parents('li').addClass('active').removeClass('hover-cls');
      jQuery(active_li).parents('li').find('a[role="menuitem"]:eq(0)').attr('aria-current', true)
    }
    // Date only field js
    $(document).on("change", '.time_removed .date', function(){
      $(this).siblings(".time").val(current_user_time_format['set_midnight']);
    });

    // Color Picker Trigger
    jQuery('.color-preview').click(function() {
      jQuery(this).siblings('input.mColorPicker').focus();
    });

    $(document).on('keyup change', '.para-mini', _.debounce(function(event) {
      var target = $(event.target);

      target.parent('.field').find('.current-count').text(target.val().length);
    }, 300));

  });

  // Convert form datepicker values to default ISO format date
  account_date_to_default = function(date) {
    return moment(date, getDateFormat("datetime_placeholder")).format("YYYY-MM-DD");
  }

  // validating whether start date is blank when end date is given and appending error message
 validate_start_date_presence = function (field_start_date, field_start_time, field_end_date, field_end_time, options) {
    if(jQuery(field_end_date).val() && jQuery(field_end_time).val()) {
          if(!(jQuery(field_start_date).val() && jQuery(field_start_time).val())) {
            var label_content = jQuery("<label>").addClass("error tooltip custom_date_error").text(options.error_msg[0])
              .attr("title",options.error_msg[0]);
            var parent_element = jQuery(field_start_date).parents("li");
            if(parent_element.find(".error").not("input").length > 0)
              parent_element.find(".error").not("input").remove();
            jQuery(field_start_date).parent().after(label_content);
            return false;
	  }
    }
    return true;
  }
 // Start date cannot be blank when end is present
  datetime_pair_validation = function(field_start_date, field_start_time, field_end_date, field_end_time, options) {
    var form = jQuery(field_start_date).closest("form");
    jQuery(form).submit(function(event){
        if  (!validate_start_date_presence (field_start_date, field_start_time, field_end_date, field_end_time, options)) {
          if(options.button_id){
            jQuery(options.button_id).button('reset');
          }
          event.stopImmediatePropagation();
          return false;
      }
    });
  };

  is_date_present = function(_dom){
    return jQuery(_dom).val() && jQuery(_dom).next().val()
  }

  updateExpiry = function(sourceObj, yearObj, monthObj, resultObj) {
    if(!is_date_present(sourceObj))
      return false
    var acq_date = sourceObj.datepicker('getDate');
    var mths_to_add = 0;
    mths_to_add += +yearObj.val() * 12;
    mths_to_add += +monthObj.val();
    resultObj.datepicker("option", "minDate", sourceObj.datepicker("getDate"));
    resultObj.datepicker('setDate', acq_date.addMonths(mths_to_add)).next().val(sourceObj.next().val()).trigger("change");
  }

  //handle datetime change events for start-end date pairs
  datetime_pair_automation = function(field_start_date, field_start_time, field_end_date, field_end_time, options) {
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

  $(document).on('change', '#itil_problem_status', function(){
      var required_closure_elements = $(".required_closure");
      if(required_closure_elements.length == 0)
        return
      var problem_status = $('#itil_problem_status option:selected').val();
      if(problem_status === "3"){
        required_closure_elements.each(function(){
          element = $(this)
          if(element.prop("type") == "checkbox")
            element.prev().remove()
          element.parents("li").find('label .required_star').remove();
          element.parents("li").find("label").append('<span class="required_star">*</span>');
          element.addClass('required');
        })
      }
      else{
        required_closure_elements.each(function(){
          element = $(this)
          element.removeClass('required');
          element.parents("li").find('label.error').remove();
          element.parents("li").find('label .required_star').remove();
          if(element.prop("type") == "checkbox" && element.prev().attr('name') != element.attr('name')){
            var hidden_checkbox_input = FactoryUI.hidden(element.attr('name'), "0")
            element.before(hidden_checkbox_input)
            element.parent().siblings('label.error').remove()
          }
        })
      }
    });

    $(document).on('change', '#itil_change_status', function(){
      var required_closure_elements = $(".required_closure");
      if(required_closure_elements.length == 0)
        return
      var change_status = $('#itil_change_status option:selected').val();
      if(change_status === "6"){
        required_closure_elements.each(function(){
          element = $(this);
          if(element.prop("type") == "checkbox")
            element.prev().remove()
          element.parents("li").find("label .required_star").remove();
          element.parents("li").find("label").append('<span class="required_star">*</span>');
          element.addClass('required');
        });
      }
      else{
        required_closure_elements.each(function(){
          element = $(this)
          element.removeClass('required');
          element.parents("li").find('label.error').remove();
          element.parents("li").find('label .required_star').remove();
          if(element.prop("type") == "checkbox" && element.prev().attr('name') != element.attr('name')){
            var hidden_checkbox_input = FactoryUI.hidden(element.attr('name'), "0")
            element.before(hidden_checkbox_input)
            element.parent().siblings('label.error').remove()
          }
        });
      }
    });

    $(document).on('change', '#itil_release_status', function(){
      var required_closure_elements = $(".required_closure");
      if(required_closure_elements.length == 0)
        return
      var release_status = $('#itil_release_status option:selected').val();
      // = 5 scenario is handled in _release_info.html.erb
      if(release_status != "5"){
        required_closure_elements.each(function(){
          element = $(this);
          element.removeClass('required');
          element.parents("li").find('label.error').remove();
          element.parents("li").find('label .required_star').remove();
          if(element.prop("type") == "checkbox" && element.prev().attr('name') != element.attr('name')){
            var hidden_checkbox_input = FactoryUI.hidden(element.attr('name'), "0")
            element.before(hidden_checkbox_input)
            element.parent().siblings('label.error').remove()
          }
        });
      }
    });

    $(document).on('change', '#time_entry_it_task_id', function(){
      if($('#time_entry_it_task_id').val() == "")
      {

        $('div.integration_container .integration-task').show();
        $("#time_entry_user_id").html(time_entry_agent_list);
        $('#time_entry_user_id').select2('val',current_user_id);
      }
      else
      {
        $.ajax({
          data: {"id": $('#timesheet_ticket_id').val() , "task_id": $('#time_entry_it_task_id').val() , "module": $('#time_entry_module_type').val()},
          type: "POST",
          url: "/itil/it_tasks/get_task_agent",
          success: function(data){
             $('#time_entry_user_id').html(data);
             $('#time_entry_user_id').select2('val',$('#time_entry_user_id').val())
          }
      });
        $('div.integration_container .integration-task').hide();
      }
    })

    $.validator.addMethod("session_timeout_min_time", function(value, element) {
      if (value>=300){
        jQuery('#text_'+element.id.match(/[0-9].+/)).removeClass('sla-error');
        return true;
      }
      else {
        jQuery('#text_'+element.id.match(/[0-9].+/)).addClass('sla-error');
        return false;
      }
    }, '');

    $.validator.addClassRules("session_timeout_time", { only_digits:true, session_timeout_min_time: true, sla_max_time: true });

});

  jQuery(document).on('submit', '.edit_helpdesk_note, .new_helpdesk_note', function(e){
    if(!jQuery(this).valid()){
      e.preventDefault();
    }
  })

//Setting max height for the related className
  function setEvenHeight(elm){
    if(elm != null){
      var elm = jQuery(elm);
      var maxHeight = Math.max.apply(null, elm.map(function (){ return jQuery(this).height(); }).get());
      elm.css('min-height', maxHeight);
    }
  }

  function removeVirusAttachments(type){
    switch(type){
      case 'note':
        Helpdesk.Multifile.resetAll('#notes_form')
        jQuery('#notes_submit').val(jQuery('#notes_submit').attr('defaultText')).button('reset');;
        break;
      case 'change_reason':
      case 'change_impact':
      case 'change_plan':
      case 'backout_plan':
      case 'problem_cause':
      case 'problem_impact':
      case 'problem_symptom':
      case 'test_plan':
      case 'build_plan':
        jQuery('#'+type+' .itil-analysis-form').find('input[type=submit]').attr("disabled", false).val(jQuery('#'+type+' .itil-analysis-form').find('input[type=submit]').attr('defaultText'));
        Helpdesk.Multifile.resetAll('#'+type+' .itil-analysis-form');
        break;
    }
  }

  jQuery.validator.addMethod('positive_number', function (val) {
        return Number(val) > 0;
  }, I18n.t('js_translations.validation_messages.positive_number'));

  jQuery.validator.addMethod('positive_number_or_empty', function (val) {
        return (Number(val) > 0 || val === '');
  }, I18n.t('js_translations.validation_messages.positive_number'));

  jQuery.validator.addMethod('notify_before_number', function (val) {
        return Number(val) < 366;
  }, 'Please enter a value within 365.');

  jQuery.validator.addMethod("whole_number", function(value, element) {
    return /^(?:[0-9]*)$/.test(value) && (value >= 0);
  }, "Please enter valid number without period.Eg. 4 ")

  jQuery.validator.addMethod('blank_positive_number', function (val) {
        return val=="" || Number(val) > 0;
  }, I18n.t('js_translations.validation_messages.positive_number'));

 //to load a loading-box
  function loading_box(container_name){
    jQuery(container_name).html("<div class='loading-box' />");
  }

  jQuery(document).on('click', "#request_item_btn", function(){
    jQuery("#request_item_btn").data('freshdialog', null);
    loading_box("#new_service_request-content");
  })

  jQuery(document).on('click', "#child_item_btn", function(){
    jQuery("#child_item_btn").data('freshdialog', null);
    loading_box("#new_service_request-content");
  })

  jQuery(document).on('click', function(e){
      var container = jQuery('.wrapper-shadow .ficon-bell-0, .wrapper-shadow .ficon-notifications');
      if (!container.is(e.target))
      {
          jQuery('.wrapper-shadow .notification-popup').hide();
      }
      else
      {
        jQuery('.wrapper-shadow .notification-popup').toggle();
        jQuery('.wrapper-shadow .notification-popup .image-lazy-load img').unveil(200, function() {
          this.style.opacity = 1;
        });
      }
    });

function changeAgentListInTask(obj){
      var data = {},
          task_obj = jQuery(obj).parents('form').find('#task_owner_id'),
          url = '/helpdesk/commons/group_agents/'+encodeURIComponent(obj.value);
      if(obj.getAttribute("data-field-name") == 'workspace_id' || obj.getAttribute("id") == 'workspace_id'){
        data = {workspace_id: obj.value };
        url = '/helpdesk/commons/group_agents';
      }
      task_obj.html("<option value='none'>...</option>");
      jQuery.ajax({
        type:        'GET',
        data:        data,
        url:         url,
        contentType: 'application/text',
        success:     function(data){
                        task_obj.html(data);
                     }

      });
      task_obj.select2('val','none')

}

function changeGroupListInTask(obj){
      var group_obj = jQuery(obj).parents('form').find('#task_group_id, #it_task_group_id');
      group_obj.html("<option value='none'>...</option>");
      jQuery.ajax({
        type:        'GET',
        url:         '/helpdesk/commons/workspace_groups/'+encodeURIComponent(obj.value),
        contentType: 'application/text',
        success:     function(data){
                        group_obj.html(data);
        }

      });
      group_obj.select2('val','none');

}

/*----------------------Attach Handlers added for 5th Merge------------------------------*/
jQuery("#ca-folder-delete-confirmation #ca-folder-delete-confirmation-submit,#cr-delete-confirmation #cr-delete-confirmation-submit").off('click');
jQuery(document).on('click', "#ca-folder-delete-confirmation #ca-folder-delete-confirmation-submit,#cr-delete-confirmation #cr-delete-confirmation-submit", function(e) {
  e.preventDefault();
  e.stopPropagation();
  if(this.id == 'ca-folder-delete-confirmation-submit'){
    var _href = jQuery(".ca-resp-folder-header #folder-controls #del").data('href'),
        _auth = jQuery("[name='csrf-token']").attr('content'),
        f = document.createElement('form');
    f.style.display = 'none';
    jQuery("#ca-folder-delete-confirmation").append(f);
    f.method = 'POST';
    f.action = _href;
    var m = document.createElement('input');
    m.setAttribute('type', 'hidden');
    m.setAttribute('name', '_method');
    m.setAttribute('value', 'delete');
    f.appendChild(m);
    var s = document.createElement('input');
    s.setAttribute('type', 'hidden');
    s.setAttribute('name', 'authenticity_token');
    s.setAttribute('value', _auth);
    f.appendChild(s);
    f.submit();
  }else
    jQuery('#ca_res_form').submit();
});

function handleDynamicSection(ticketCustomLookup){
  jQuery('.dynamic_sections').on("change", function(){
        change_dynamic_sections(this, null,  ticketCustomLookup);
  }).trigger('change');
}

set_sidebar_height = function() {
  if (jQuery("#rightCol").height() > jQuery("#leftcol").height()) {
    jQuery("#leftcol").css("minHeight",jQuery("#rightCol").height());
  }else{
    jQuery("#leftcol").css("minHeight","650px");//To revert back to default height on change of view/filter
  }
}

function uniqueCodeGenerator(name){
    var namearr = name.split('');
    var hash = 0;
    namearr.each(function (char) {
      hash = (char.charCodeAt(0)*2) + ((hash << 5) - hash)
    });
    return hash % 5;
}

function set_context_search(controller_action){
  //Module Search select code
  if(selected_tab && !(selected_tab instanceof jQuery)){ //When traversing from certain ember modules
    selected_tab = jQuery(selected_tab);
  }
  var selected_tab_name = selected_tab && selected_tab.data("tabName");
  switch(selected_tab_name){
    case "tickets":
      document.body.setAttribute('data-search', 'helpdesk_ticket');
      break;
    case "projects":
      document.body.setAttribute('data-search', 'project_issue');
      break;
    case "purchase_orders":
      document.body.setAttribute('data-search', 'purchase_order');
      break;
    case "problems":
      document.body.setAttribute('data-search', 'itil_problem');
      break;
    case "changes":
      document.body.setAttribute('data-search', 'itil_change');
      break;
    case "releases":
      document.body.setAttribute('data-search', 'itil_release');
      break;
    case "solutions":
      document.body.setAttribute('data-search', 'solution_article');
      break;
    case "contracts":
      document.body.setAttribute('data-search', 'cmdb_contract');
      break;
    case "inventory":
      document.body.setAttribute('data-search', 'cmdb_configitem');
      break;
    case "admin":
      switch(controller_action){
        case "itil/requesters":
          document.body.setAttribute('data-search', 'user');
          break;
        case "agents":
          document.body.setAttribute('data-search', 'agent');
          break;
        case "itil/departments":
          document.body.setAttribute('data-search', 'itil_department');
          break;
        case "itil/cabs":
          document.body.setAttribute('data-search', 'itil_cabs');
          break;
        default:
          document.body.removeAttribute('data-search');
          break;
      }
      break;
    default:
      document.body.removeAttribute('data-search');
      break;
  }
}

function layoutResize(layoutClass1, layoutClass2){
  "use strict"
  var mainbar = jQuery(layoutClass1),
      sidebar = jQuery(layoutClass2)

  // Remove sidebar if empty
  if (!jQuery.trim(sidebar.html())) sidebar.remove()

  // If no sidebar is present make the main content to stretch to full-width
  if (!sidebar.length) {
      mainbar.removeClass("main")
  }

  // If no mainbar is present make the sidebar content to stretch to full-width
  if (!mainbar.length) {
      sidebar.removeClass("sidebar")
  }

  // Setting equal height for main & sidebar if both are present
  if (mainbar.length || sidebar.length) {
      jQuery(layoutClass1 + ", " + layoutClass2)
          .css("minHeight", Math.max(mainbar.outerHeight(true), sidebar.outerHeight(true)))
  }
}
/*
  Helper to undo repetitive initialization of a modal on every show,
  typically to be called on 'shown' event of a modal / before modal content becomes visible.

  @params : modalEl:String - Modal Selector Element
  @usage  : ItilUtil.unwrapModal('#remove-attachment-modal');
 */
ItilUtil.unwrapModal = function(modalEl){
  var $header = jQuery(modalEl).find('.modal-header');
  if($header.length > 1) {
    $header.first().remove();
    jQuery(modalEl).find('.modal-footer').last().remove();
    if($header.parent().hasClass("modal fade")) {
      $header.unwrap();
      $header.unwrap();
    }
  }
}

// Clear Date and Time fields
jQuery(document).on('click', '.clear_date_time', function(){
  jQuery(this).removeClass('active').siblings('input.datepair').val('');
});

// Clear only Date field
jQuery(document).on('click', '.clear-date', function(){
  jQuery(this).removeClass('active').siblings('input.date-input-field').val('');
});

jQuery(document).on('click', '#freshchat-header-icon', function(e) {
  e.preventDefault();
  window.fcWidget.open();
});

/**
 * String formatter helper
 *
 * @param str    String with placeholders
 * @param args   Value(s) to replace the placeholders
 * @usage        ItilUtil.format("Error: {0}. Please try again.", "value cannot be empty")
 * @usage        ItilUtil.format("/admin/module/param={0}", 12)  --> "/admin/module/param=12"
 * @usage        ItilUtil.format("/admin/module/param1={0}&&param2={1}", [100, 200])  --> "/admin/module/param1=100&&param2=200"
 * @usage        ItilUtil.format("/admin/module/param1={0}&&param2={1}&&param3={0}", [777, 200])  --> "/admin/module/param1=777&&param2=200&&param3=777"
 * @returns      Formatted string
 */
ItilUtil.format = function(str, args) {
    var formatted = str;
    if(_.isArray(args)) {
        _.each(args, function(arg, i){
            var exp = "\\{" + i + "\\}";
            var re = new RegExp(exp,"g"); // replace all occurrences
            formatted = formatted.replace(re, arg);
        });
    } else if(_.isString(args) || _.isNumber(args)) {
        formatted = formatted.replace("{" + 0 + "}", args);
    }
    return formatted;
};

function privateApiAjax(payload){
  defaults = {
    contentType: "application/json",
    beforeSend: function(jqXHR, settings){
      if(window.APP_ENV === "development"){
        settings.crossDomain = true;
        settings.xhrFields = { withCredentials: true }
      }
    },
    error: function(jqXHR, textStatus, errorThrown) {
      if(typeof ItilUtil !== 'undefined') {
        ItilUtil.handleCommonAjaxErrorsHbs(jqXHR.status);
      }
  }

  };

  return jQuery.ajax(jQuery.extend(defaults, payload));
}

/**
 * Helper for class inheritance
 *
 * @param childClass
 * @param parentClass
 */
ItilUtil.inherits = function(childClass, parentClass) {
    childClass.prototype = Object.create(parentClass.prototype);
    childClass.prototype.constructor = childClass;
};

/**
* Generic HBS renderer
*
* @param {Object} options {el, compiledTemplateFn, data}
* @constructor
*/
function HBSComponent(options) {
    this.$el = jQuery(options.el);											                                  /* Initialize */
    var htmlString = options.compiledTemplateFn(options.data || '');
    options.append                              // append: this.$el --> will act as parent container, and not the rendering element.
        ?  this.$el.append(htmlString)
        : (options.replace                      // replace: this.$el -->  is the one that is getting replaced with the given html content
                ? this.$el.replaceWith(htmlString)
                : this.$el.html(htmlString)     // default: this.$el --> takes the given html string as its innerHTML
        );                                                                                                    /* Render */
}
ItilUtil.hideHeaderBanner = function(bannerName, disableUrl, bannerID ){
    jQuery.ajax({
      url: disableUrl,
      type: "POST",
      data: {
        "banner_name": bannerName
      },
      success: function(respose) {
        jQuery(bannerID).slideUp();
      }
    });
};
function unique_code(username){
	var IMAGES_LENGTH = 5,hash = 0,unique_code;
	for(var i=0; username[i] ; i++){
		hash = username[i].charCodeAt(0) + ((shift(hash,5) - hash));
		hash %= IMAGES_LENGTH;
	}
	unique_code = hash % IMAGES_LENGTH;
    return unique_code;
}

// from frontend/app/utils/hash-code.js
function hash_code(str) {
	let hash = 0;
	if (str.length === 0) {
		return hash;
	}
	for (let i = 0; i < str.length; i++) {
		let character = str.charCodeAt(i);
		// Left Shift Operation
		hash = ((hash << 5) - hash) + character;
		// Bitwise AND Operation
		hash = hash & hash;
	}
	hash = (hash < 0) ? (-1 * hash) : hash;
	return hash;
}

function shift(number, shift) {
    return number * Math.pow(2, shift);
}
function conv_imgerror(img) {
	img.src="/assets/misc/profile_blank_medium.gif";
}

/**
  *  jQuery DataTable Custom Sort action
  *
  *  @param {String} tableSortOrder
  *  @param {jQuery Element} $table
  *  @param {String} module
  *  @param {String} tableSortCol
  *
  *  Used by '/requestors/index.html.erb' , '/agents/index.html.erb' & 'contracts/_list_contracts.html.erb'
  */
ItilUtil.dataTableColumnSortAction = function(params) {
    if(params.tableSortCol) {
      var $sortingTH = jQuery(params.$table).find('#'+params.tableSortCol);
      // Set the sort boolean to track the state of order
      $sortingTH.data('isSortASC', (params.tableSortOrder === "ASC"));

      // Set inital sort order icon in the column
      $sortingTH.removeClass().addClass('sorting_' + params.tableSortOrder.toLowerCase());
    }

    var $tableHeader = params.$table.find('th');

    // Unbind default click handler
    $tableHeader.unbind('click.DT');

    var customSortHandler = function(e) {
      var $this = jQuery(this);
      var order = $this.attr('id');

      var disabled = $this.hasClass('sorting_disabled');

      if (!disabled){

        var tableSort = $this.data('isSortASC');
        if(tableSort) {

          tableSortOrder = "DESC";
          $this.data('isSortASC', false);
        } else {
          tableSortOrder = "ASC";
          $this.data('isSortASC', true);
        }

        // Prepare params
        var data = { order_type: tableSortOrder };

        if (params.license_type) {
          data.license_type = params.license_type;
        }

        var key = ((params.module === 'requester') ? 'order_by' : 'order');  // Key handling for different modules
        data[key] = order.toLowerCase();

        var url = window.location.pathname;

        if(params.module === 'contract')
        {
          url = '/cmdb/contracts/filter/'+ params.currentFilter;
          if(params.filterParam){
            data["data_hash"] = params.filterParam;
          }
        }

        jQuery.ajax({   // renders response via RJS ()
          url: url,
          type: "GET",
          data: data,
          dataType: "script"

        });
      };
  }

    // Bind custom click handler
    $tableHeader
      .off('click', customSortHandler)
      .on('click', customSortHandler);
}

ItilUtil.lazyListLoadHandlebars = function(options) {
  // elem, total_pages, url, data, load_message, params
  this.page = 0, this.total_pages = 1, this.loadingData = false;
    /*
    Options:
      1. elem - Elem container for the list
      2. template - hbs template to list the data
      3. url - for API
      4. data - Data For API Call
      5. scrollPercent (optional)
      6. type - HTTP Request Type (optional)
      7. load_message - Loading message for the data (optional)
      8. OnBeforePageLoad - callback function before loading every page
      9. OnPageLoadComplete - callback function after each page load
      10. OnLoadComplete - callback function after all pages are loaded successfully
    */
    var jsonInputData = options.data, _self = this;
    this.type = options.type || "GET";

    this.render = function(data) {
      this.removeLoader();
      jQuery(options.elem).append(options.template(data));
      this.loadingData = false;
      if(this.page == this.total_pages)
        this.removeLoader();
      else
        this.addLoader();
      options.OnPageLoadComplete && options.OnPageLoadComplete();
    }

    this.removeLoader = function() {
      jQuery(".loading-box").remove();
    }

    this.addLoader = function() {
      jQuery(options.elem).append("<div class='loading-box'/>")
    }

    this.checkScrollHeight = function(){
      if(jQuery(options.elem).find('.loading-box').length) {
        var loaderTop = jQuery(options.elem).find('.loading-box').offset().top;
        var windowTop = jQuery(window).scrollTop();
        var windowBottom = windowTop + jQuery(window).height();
        if (loaderTop < windowBottom) {
          _self.initList();
        }
      }
    }

    this.initList = function() {
      if(this.page < this.total_pages) {
        jsonInputData.page = ++this.page;
        this.loadingData = true;
        privateApiAjax({
          url: options.url,
          data: jsonInputData,
          type: this.type,
          success: function(data,condition,responseheaders){
            data.total_count = data.total_count || responseheaders.getResponseHeader("X-Total-Count") || 1;
            _self.total_pages = data.total_pages || Math.ceil(data.total_count / jsonInputData.per_page); //Need total pages or total count
            _self.render(data);
            _self.checkScrollHeight();
          }
        });
      }
    }

    jQuery(options.scroll_elem || options.elem).on('scroll', function() {
      var scrollPercent = 100 * this.scrollTop / (this.scrollHeight-this.clientHeight);
      if(!_self.loadingData && scrollPercent > (options.scrollPercent || 99)) {
        _self.initList();
      }
      // For images lazy load
      setTimeout(function(){
        jQuery(window).trigger("lookup.unveil");
      },0);
    });

    this.initList();
};

/*
This function will generate a confirmation modal based on freshdialog UI

Usage:

  ItilUtil.createConfirmModal({
    title: "Confirm Delete", // optional - Modal header text
    contentSource: "#somecontent" // ID contains HTML code to display inside modal
  });

  ItilUtil.createConfirmModal({
    content: "<p>Are you sure want to delete?</p>", // HTML code
    confirmCallback: confirmCallback // callback funciton to execute on clicking on confirm btn
  });
*/
ItilUtil.createConfirmModal = function(settings){

  var options = jQuery.extend({
                  width: '560px', // TODO [CLEANUP_CLASSIC_UI]: Remove width
                  title: I18n.t('js_translations.confirm'),
                  classes: 'modal-medium',
                  submitClass: 'btn btn-primary',
                  close_label: I18n.t('js_translations.cancel'),
                  submit_label: I18n.t('js_translations.confirm'),
                  content: '',
                  contentSource: '',
                  backdrop: true,
                  keyboard: true
                }, settings );
  var modal_content = '<a id="itil_confirm_btn" class="hide" rel="freshdialog" '+
            'title="'+options.title+'" data-target="#itil_confirm_target" '+
            'data-width="'+options.width+'" data-close-label="'+options.close_label+'" '+
            'data-submit-label="'+options.submit_label+'" data-submit-class="'+options.submitClass+'" '+
            'data-classes="auto-height ' + options.classes + '" data-close-on-submit="true" data-destroy-on-close="true"' +
            'data-backdrop="' + options.backdrop + '" ' + 'data-keyboard="' + options.keyboard + '" ';

  if (options.templateFooter) {
    modal_content += 'data-template-footer="' + options.templateFooter + '"></a> ';
  } else {
    modal_content += '></a>';
  }

  if(options.contentSource != '')
    options.content = jQuery(options.contentSource).html();

  modal_content += '<div id="itil_confirm_target" class="hide">'+ItilUtil.unEscapeSpecialChars(options.content)+'</div>';

  init();

  function destroyElements(){
    jQuery('#itil_confirm_btn').remove();
    jQuery('#itil_confirm_target').remove();
  }

  function attachEvents(){
    if(typeof settings.confirmCallback === 'function')
      jQuery('#itil_confirm_target-submit').one('click', function(){
        settings.confirmCallback();
      });

    if(typeof settings.cancelCallback === 'function')
      jQuery('#itil_confirm_target-cancel').one('click', function(){
          settings.cancelCallback();
      });
  }

  function init(){
    destroyElements();

    jQuery('body').append(modal_content);
    jQuery('#itil_confirm_btn').trigger('click');

    attachEvents();
  }
}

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
    textBoxSelector: "input[type='text']:not(.multi_lookup, .autocomplete_dropdown)",
    events: ['keydown', 'change'],
  };

  var currOptions = jQuery.extend({}, defaultOptions, options);
  jQuery(form).find(currOptions.textBoxSelector).attr('maxlength', currOptions.maxlength).on(currOptions.events.join(' '), function (e) {
    if (this.value.length >= currOptions.warningMsgIndexLength) {
      var validateEle = jQuery(form).validate();
      var errors = {};
      errors[this.name] = I18n.t('js_translations.warning.maxlength_restriction', {
        maxlength: currOptions.maxlength
      });
      validateEle.showErrors(errors);
    }
  });
}

ItilUtil.handleRedactorUpload = function(elementId) {
    jQuery('body').on('click.associate-modal' ,".redactor_btn_image,.redactor_dropdown a, .redactor_editor img", function(){
        jQuery('#redactor_modal').addClass("side-modal sidePanel_redactor_modal");
        jQuery("#redactor_modal_close").addClass("ficon-left_arrow_tail").html("");
        jQuery("#redactor_modal_header").addClass("sideBarRedActHeader");
        jQuery("#redactor_modal_overlay").remove();
    });
    jQuery(".associate-modal .close").click(function() {
        jQuery("#redactor_modal_close").click();
    });
    if(elementId !== undefined && (elementId === "child_ticket" || elementId === "assetModalTicket")) {
        jQuery(".associate-modal .close, #"+elementId+"-cancel, #"+elementId+"-submit, .sidePanelCannedRes #close_cr").click(function() {
            jQuery('#canned_responses').modal("hide");
            jQuery(".sideBarCannedOpac").remove();
        });
    }
};

/*
    handle_for_rtl - right to left handling for arabic/hebrew languages
    this will check for rtl attribute and add embedded unicode characters to display datetime correctly
*/
ItilUtil.getDateTime = function(dateTime,formatType ,show_time ,handleForRtl){
    var htmlTag = jQuery("html");
  var format = htmlTag.data("dateFormat");
  var return_date="";
  if (moment && dateTime) {
    if(show_time){
      if(window.hasUpdatedPlugins) {
        return_date = moment(dateTime).utcOffset(dateTime).format(DATE_FORMATS[format][formatType]) + ' ' + moment(dateTime).utcOffset(dateTime).format(current_user_time_format['moment']);
      } else {
        return_date = moment(dateTime).zone(dateTime).format(DATE_FORMATS[format][formatType]) + ' ' + moment(dateTime).zone(dateTime).format(current_user_time_format['moment']);
      }
    }else{
      return_date = moment(dateTime).format(DATE_FORMATS[format][formatType]);
    }
  }
  else {
    return_date = dateTime;
  }
  if(handleForRtl && htmlTag.attr('dir') === 'rtl' ){
      return_date = return_date.replaceAll(" "," &#8235;");
  }
  return return_date;
};

/*
This will return Date or Time value from API format like: "2019-11-22T17:11:29+05:30"
Usage:
ItilUtil.getDateOrTime("2019-11-22T17:11:29+05:30"); // Get only Date ->"22-11-2019"
ItilUtil.getDateOrTime("2019-11-22T17:11:29+05:30", true); // Get only Time -> "5:11pm"
*/
ItilUtil.getDateOrTime = function(value, isTime, formatType){
  if(isTime) {
    if(window.hasUpdatedPlugins){
      return moment(value).locale('en').utcOffset(value).format(formatType ? formatType : current_user_time_format['moment']);
    }
    return moment(value).lang('en').zone(value).format(formatType ? formatType : current_user_time_format['moment']);
  }
  if(window.hasUpdatedPlugins){
    return moment(value).utcOffset(value).format(formatType ? formatType : getDateFormat('datetime_placeholder'));
  }
  return moment(value).zone(value).format(formatType ? formatType : getDateFormat('datetime_placeholder'));
};

/*
  This method addPathInfoToAssetTypeSelect2, is used to add path info to AssetType Select2 Dropdown.
  Usage:
  options = { width, placeholder, cssClass }
  ItilUtil.addPathInfoToAssetTypeSelect2(selectEl, options); //with options
  ItilUtil.addPathInfoToAssetTypeSelect2(selectEl); //without options
*/
ItilUtil.addPathInfoToAssetTypeSelect2 = function(selectEl, options){
  if(!options){
    options = {};
  }
  selectEl.select2({
    placeholder: options.placeholder,
    containerCssClass : options.cssClass,
    width: options.width,
    formatResult: function(item){
      var path = jQuery(item.element).attr('data-path') || "";
      return '<div class="ellipsis">' + item.text + '</div><span class="path_info hide">' + (path || '') + '</span></div>';
    }
  });
  //maxWidth of the asset type path that can be displayed before showing ellipsis
  var maxWidth = selectEl.data('select2').dropdown.width() - 30;
  var tempSpan = jQuery('<span />').attr('class', 'path_info hide').html('');
  //Createing a temp span element to calculate the true width of the path string
  jQuery("body").append(tempSpan);

  selectEl.find("option").each(function(){
    var thiss = jQuery(this);
    var path = thiss.attr("data-path");
    tempSpan.text(path);
    if(maxWidth > 0 && tempSpan.width() > maxWidth){
        while (tempSpan.width() > maxWidth)
        {
              path = path.slice(1);
              tempSpan.text(path);
        }
        path = "..." + path;
        //Updating the data-path attribute in the select options so, formatresult readily renders it, without pre-processing.
        thiss.attr("data-path", path);
    }
  });
  jQuery(tempSpan).remove();



  selectEl.data('select2').dropdown.find('input').on('keyup',function(){
    var hasNovalue = (jQuery(this).val() === "");
    jQuery(".select2-results .path_info").toggleClass("hide", hasNovalue);
  });
}

ItilUtil.setViewMoreWithAutoHeight = function(targetElement, options){
  jQuery(targetElement).readmore({
      selector: targetElement,
      collapsedHeight: options.collapsedHeight || 50,
      moreLink: options.moreLink || '<a href="#">'+I18n.t('js_translations.readmore.view_more')+'</a>',
      lessLink: options.lessLink || '<a href="#">'+I18n.t('js_translations.readmore.hide')+'</a>',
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

ItilUtil.highlightCannedResponsePlaceholders = function(){
    var placeholderItem = jQuery(".placeholder-errors");
    if (placeholderItem.text().length > 0){
       var placeholders = placeholderItem.text().split(',');
       jQuery.each(placeholders,function(index, item){
          if (item === " "){
            return;
          }
           var pattern = new RegExp("({{[\\s| &nbsp;]*)"+item+"([^{}]*}?[^}])", "g");
           var replaceContent = jQuery(".redactor_editor").html().replace(pattern,"$1<span class='show-red'>"+item+"</span>$2")
          jQuery(".redactor_editor").html(replaceContent);

       });
    }
}

ItilUtil.userDepartmentAndTicketPermissionEvents = function(userDeptEle, departmentsAsHead){
  // ADDING FLAG FOR DECOUPLING DEPARTMENT HEAD AND SEE ALL DEPARTMENT TICKETS
  var selectedDepartmentsWithHead = [];
  var $userDepartmentHead = jQuery('#user_department_head');
  var $userDepartmentAssociatedChanges = jQuery('#user_change_department_head');
  jQuery(userDeptEle).select2('data').each(function(item){selectedDepartmentsWithHead.push(item.id)});
  selectedDepartmentsWithHead = _.intersection(departmentsAsHead, selectedDepartmentsWithHead);
  jQuery(userDeptEle).on("select2-selecting", function(e) {
    if(departmentsAsHead.indexOf(e.val) >= 0) {
      selectedDepartmentsWithHead.push(e.val);
    }
    if(selectedDepartmentsWithHead.length > 0) {
      $userDepartmentHead.prop("checked", true);
    }
    $userDepartmentHead.prop("disabled", false);
    $userDepartmentAssociatedChanges.prop("disabled", false);
  })
  jQuery(userDeptEle).on("select2-removed", function(e) {
    selectedDepartmentsWithHead = _.without(selectedDepartmentsWithHead, e.val);
    if(jQuery(userDeptEle).val() === "") {
      $userDepartmentAssociatedChanges.removeAttr('checked').prop("disabled", true);
      if(selectedDepartmentsWithHead.length === 0){
        $userDepartmentHead.removeAttr('checked').prop("disabled", true);
      }
    }
  })
}

ItilUtil.disableDepartmentHead = function(userDeptEle) {
  var $userDepartmentHead = jQuery('#user_department_head');
  var $userDepartmentAssociatedChanges = jQuery('#user_change_department_head');
  if (jQuery(userDeptEle).val() != "") {
    $userDepartmentHead.prop("disabled", false);
    $userDepartmentAssociatedChanges.prop("disabled", false);
  } else {
    $userDepartmentHead.removeAttr('checked').prop("disabled", true);
    $userDepartmentAssociatedChanges.removeAttr('checked').prop("disabled", true);
  }
}

ItilUtil.profileImageUrl = function(actor_id) {
  return API_V2_PATH+'/users/'+actor_id+'/profile_image_no_blank?hashval='+fsCryptoJS.MD5('actor_id:'+actor_id).toString();
}

/**
 * Initialize marketplace v2 manager, to be invoked only inside document.ready
 *
 * @param { String } page
 */
ItilUtil.initMarketpalceV2Manager = function (page) {
  var marketplaceAdapter = new MarketplaceAdapter();
  var marketplaceManager = window.marketplaceUniqueManager || new MarketplaceManager(marketplaceAdapter.getGalleryAdapter());
  var marktplaceEventHandler = function(event) {
    if (event.event_type === 'install' || event.event_type === 'settingsUpdate' || event.event_type === 'update') {
      // Redirecting to gallery view when user try to install native apps
      if (event.extension_type !== 4) {
        privateApiAjax({
            type: 'PUT',
            url: API_V2_PATH+'/gallery_v2_prerequisites/update_cache',
            contentType: 'application/json',
            data: JSON.stringify({'extension_name': event.extension_name, 'install': true, 'version_id': event.version_id })
        });

        if (page === 'workflow') {
          setTimeout(function() {
            window.location.reload();
          },500);
        }
        ItilUtil.flashMsg(I18n.t('js_translations.application.install.success'), null, 2000);
        jQuery('.appbrowser-close').click();
      } else {
        window.location.href = '/a/admin/marketplace/gallery?route=app&id='+ event.extension_id;
      }
    }
  };
  window.marketplaceV2 = {
    marketplaceManager: marketplaceManager,
    marktplaceEventHandler: marktplaceEventHandler
  };
}

ItilUtil.createOmnibarLogoutRestrictCookie = function() {
    var date = new Date();
    date.setTime(date.getTime()+(30*1000)); //setting expiry after 30 seconds from the current time
    document.cookie = 'omnibar_logout_restrict=true; expires='+date.toUTCString()+'; path=/';
}

ItilUtil.createBrowserNativeEvent = function (eventName) {
  var event;
  if (typeof (Event) === 'function') {
    // Not supported in IE (https://developer.mozilla.org/en-US/docs/Web/API/Event)
    event = new Event(eventName);
  } else {
    event = document.createEvent('Event');
    event.initEvent(eventName, true, true);
  }
  return event;
}

ItilUtil.TrapFocusInsideModal = function(modalId) {
  this.$modal = jQuery(modalId);
  this.$elements = 'a[href]:not([disabled], .disabled), button:not([disabled], [aria-hidden=true]), textarea:not([disabled]), input[type="text"]:not([disabled]), input[type="radio"]:not([disabled]), input[type="checkbox"]:not([disabled]), select:not([disabled])';
  this.focusableEls = this.$modal.find(this.$elements);
  this.firstFocusableEleInModal = this.focusableEls[0]; // first focusable element in the popup modal
  this.lastFocusableEleInModal = this.focusableEls[this.focusableEls.length - 1]; // last focusable element in the popup modal
}

ItilUtil.TrapFocusInsideModal.prototype = {
  init: function() {
    this.attachEvents();
  },
  attachEvents: function(){
    document.addEventListener('keydown', this.handleFocusInsideModel.bind(this), true);
    document.addEventListener('focus', this.setInitialFocusOnModel.bind(this), true);
  },
  detachEvents: function(){
    document.removeEventListener('keydown', this.handleFocusInsideModel.bind(this), true);
    document.removeEventListener('focus', this.setInitialFocusOnModel.bind(this), true);
  },
  handleFocusInsideModel: function(e) {
    if (e.key === 'Tab' || e.keyCode === 9) {
        if ( e.shiftKey ) /* shift + tab */ {
            // if the focus is at the first element and on clicking shift + tab it will focus the last foucusable element in the modal
            if (document.activeElement === this.firstFocusableEleInModal) {
                this.lastFocusableEleInModal.focus();
                e.preventDefault();
            }
        } else /* tab */ {
            // if the focus is at the last element and on clicking tab it will focus the first foucusable element in the modal
            if (document.activeElement === this.lastFocusableEleInModal) {
                this.firstFocusableEleInModal.focus();
                e.preventDefault();
            }
        }
    }
  },
  setInitialFocusOnModel: function(e) {
      if(this.$modal[0] && !this.$modal[0].contains(document.activeElement)) {
          jQuery(this.firstFocusableEleInModal).focus();
          e.preventDefault();
      }
  }
}
ItilUtil.determineDropdownExpandDirection = function ($dropdownOptionsContainer, $dropdownValueContainer) {
  // Invisibly expand the dropdown menu so its true height can be calculated
  $dropdownOptionsContainer.addClass('dropdown-visibility')
  // Remove already existing css top property to redetermine it
  $dropdownOptionsContainer.removeAttr('style');
  // Determine whether bottom of menu will be below window at current scroll position
  if ($dropdownOptionsContainer.offset().top + $dropdownOptionsContainer.outerHeight() > jQuery(window).innerHeight() + jQuery(window).scrollTop()){
    $dropdownOptionsContainer.css({
      bottom: ($dropdownValueContainer.height() + 3) + 'px'
    });
  }
  // Return dropdown menu to fully hidden state
  $dropdownOptionsContainer.removeClass('dropdown-visibility');
}

ItilUtil.wsDropdownOptions = function(option, element) {
  var optionElement = jQuery(option.element);
  var wsData = optionElement.data();

  if (option.text == "...") return jQuery("<div>").text("...");

  var logoData = {
    workspace_logo: wsData.logoPresent ? wsData.logoUrl : null,
    name: option.text,
    preferences: { logo_id: wsData.logoId, logo_icon: wsData.logoIcon },
    logo_cls: 'small-drop'
  };
  if (jQuery(element).hasClass('select2-chosen') && option.id < 2) {
    logoData['wrapper_class'] = 'hide-logo';
  }

  if (window.account_attributes && window.account_attributes.mode && window.account_attributes.mode === 'msp') {
    logoData.show_name = true;
    return Handlebars.helpers.workspace_logo(logoData, "/images/fillers/profile_blank_thumb.gif").string;
  }
  return HBSUtils.getPartials("workspace")["_logo"](logoData);
}

ItilUtil.redefineWsSelect2 = function(element_selector, formatSelectionCallback) {
  var callback = formatSelectionCallback || ItilUtil.wsDropdownOptions;
  var wsElement = jQuery(element_selector);

  if (wsElement.data("select2")) wsElement.select2("destroy");

  wsElement.select2(
    {
      containerCssClass: 'select2-ws-field',
      formatResult: ItilUtil.wsDropdownOptions,
      formatSelection: callback,
      minimumResultsForSearch: -1,
      containerCssClass: 'workspace-dropdown'
    }
  );
}

// This will replace prefix text of WS logo with image, once loaded
ItilUtil.onWsLogoLoaded = function(elm){
  jQuery(elm).removeClass('invisible')
            .closest('.ws-icon').addClass('ws-image').removeClass('ws-logo ws-logo-loader')
            .find('.logo-name').remove();
}

// This will remove image loader background when there is an error in fetching image
ItilUtil.onWsLogoError = function(elm) {
  jQuery(elm).closest('.ws-icon').removeClass('ws-logo-loader');
}

ItilUtil.randomNumFromInterval = function(min, max) {
  return Math.floor(Math.random() * (max - min + 1) + min);
}

ItilUtil.checkIfURLMatchesRegex = function(regexArr, url) {
  return regexArr.some(function (key) {
    return !!url.match(key);
  });
}

ItilUtil.getBase64Image = function(img, imgType) {
  var imgFileType = imgType || 'image/png';
  var canvas = document.createElement("canvas");
  canvas.width = img.naturalWidth;
  canvas.height = img.naturalHeight;
  var ctx = canvas.getContext("2d");
  ctx.drawImage(img, 0, 0);
  return canvas.toDataURL(imgFileType);
}

// common event inline manual kind of popup for "Got it" button in the popup
// refer this themplate file - public/hbs-templates/workspace/feature_guide.hbs
ItilUtil.addEventForNudgePopup = function() {
  var $parentContainer;
  jQuery(document).off('click', '#close-guide-info').on('click', '#close-guide-info', function() {
    $parentContainer = jQuery(this).closest('.feature-info-container');
    $parentContainer.hide();
    $parentContainer.remove();
  })
}

ItilUtil.reInitWorkspaceInlineManual = function(topicId) {
  if(window.inline_manual_player) {
    inline_manual_player.deactivate(topicId);
    inline_manual_player.update();
  }
}

ItilUtil.convertSecsToDays = function(secs){
  return Math.floor(secs / 60 / 60 / 24);
}

/*
  - Used to add margin zero to <p> tag.
  - Currently this was used in email message which we get from redactor,
    to remove unwanted margin in email notification.
*/
ItilUtil.addMarginZeroToPTag = function(htmlString) {
  var div = document.createElement('div');
  div.innerHTML = htmlString;
  Array.from(div.querySelectorAll('p')).forEach(function(p) {
    if(!p.style.margin) {
      p.style.margin = '0';
    }
  });
  return div.innerHTML;
}

/*
  Liquid templates are often used to generate dynamic content by embedding expressions like {{ variable }} or {% control structures %}.
  This method extracts and isolates these expressions from a given text.
  Input: "{% if ticket.id == 1 %} {{ticket.id}} {% endif %} {{ticket.requester.cf_salary_field}}"
  Output: ["if", "ticket.id", "==", "1", "ticket.id", "ticket.requester.cf_salary_field"]
*/
ItilUtil.tokenizeLiquidExpressions = function(text) {
  if(!text) return [];

  // 1. Extract Liquid expressions by capturing the contents with {{ ... }} and {% ... %} expressions.
  var extractedExpressions = text.match(/{{[^}]+}}|{%[^%]+%}/g) || [];

  // 2. Remove Liquid-specific syntax ({{ }} or {% %}) from expressions
  var withoutLiquidSyntax = extractedExpressions.map(expression => expression.replace(/{{|}}|{%|%}/g, '').trim());

  // 3. Split by whitespace and flatten
  var flattenExpressions = withoutLiquidSyntax.flatMap(function(expression) { return expression.split(/\s+/) });

  return flattenExpressions;
}


/**
 * Checks if the given URL is a valid Vite application entry path.
 *
 * @param {string} url - The URL to be validated.
 * @returns {boolean} - Returns true if the URL matches the Vite application path pattern, otherwise false.
 */
// ItilUtil.isValidViteApplicationPath = function(url) {
//   // Define the regex pattern for full URLs, including optional port numbers
//   const regex = /^https?:\/\/[a-zA-Z0-9.-]+(:\d+)?\/vite\/(assets\/application-[a-zA-Z0-9]+\.(js|css)|entrypoints\/application\.tsx)$/;

//   // Test the URL against the regex pattern
//   return regex.test(url);
// }

/**
 * Inserts a script element into the document head, programatically.
 *
 * @param { src, id, crossOrigin, type } params
 * params.src : string
 * params.id : string
 * params.crossOrigin : 'anonymous' | 'use-credentials'
 * params.type : string
 * @returns
 */
ItilUtil.insertScript = function ({ src, id, crossOrigin, type } = {}) {
  if (document.getElementById(id)) return;

  const script = document.createElement('script');
  src && (script.src = src);
  id && (script.id = id);
  crossOrigin && (script.crossOrigin = crossOrigin);
  type && (script.type = type);

  document.head.appendChild(script);
};

/**
 * Inserts a link element into the document head, programatically.
 *
 * @param { rel, href, as, crossOrigin, media, type, id } params
 * params.rel : 'stylesheet' | 'modulepreload'
 * params.href : string
 * params.as : 'style' | 'font' | 'image' | 'script' | 'document' | 'fetch' | 'track' | 'worker'
 * params.crossOrigin : 'anonymous' | 'use-credentials'
 * params.media : string
 * params.type : string
 * params.id : string
 * @returns {void}
 */
ItilUtil.insertLink = function ({ rel, href, as, crossOrigin, media, type, id } = {}) {
  if (document.getElementById(id)) return;

  const link = document.createElement('link');
  rel && (link.rel = rel);
  href && (link.href = href);
  as && (link.as = as);
  crossOrigin && (link.crossOrigin = crossOrigin);
  media && (link.media = media);
  type && (link.type = type);
  id && (link.id = id);

  document.head.appendChild(link);
};

/**
 * we are adding a safe fallback value, if the lastModified is negative
 * REF - FS-250779
 * @param {number} lastModified
 * @returns {number} - Returns the last modified time of the file.
 */
ItilUtil.getLastFileModifiedTime = function(lastModified) {
    if (lastModified > 0) {
        return parseInt(lastModified, 10) / 1000;
    }
    return moment.utc().unix() + moment.utc().milliseconds() / 1000;
}


/*
This will check if a value is an integer (digits only, no decimal point)
Usage:
ItilUtil.isIntegerValue(123); // Returns true
ItilUtil.isIntegerValue("123"); // Returns true
ItilUtil.isIntegerValue("123.89"); // Returns false (has decimal)
ItilUtil.isIntegerValue(null); // Returns false
ItilUtil.isIntegerValue("abc"); // Returns false
*/
ItilUtil.isIntegerValue = function(value) {
  if (value === null || value === undefined || value === '') {
    return false;
  }
  // Must be digits only (no decimal point)
  return /^\d+$/.test(String(value));
};

ItilUtil.getDateInGivenFormat = function(value, format) {
  var isNumber = typeof Number(value) === 'number';
  var m = moment(value);
  
  if (!m.isValid() || isNumber) {
    return null;
  }
  
  return m.format(format);
}

/**
 * Generic API error handler.
 * Shows first error message via toastr; handles 500/403 with locale messages.
 *
 * @param {Object} opts
 * @param {Array} opts.errors - List of error objects
 * @param {string} opts.fallbackLocaleKey - I18n key when errors array is empty (e.g. 'js_translations.common.something_went_wrong')
 */
ItilUtil.handleException = function (opts) {
  var error = opts.error,
      fallbackLocaleKey = opts.fallbackLocaleKey || 'js_translations.common.something_went_wrong',
      message,
      status,
      errorI18nMap = {
        '500': { message: 'js_translations.common.something_went_wrong', type: 'error' },
        '403': { message: 'js_translations.common.not_allowed_to_perform_action', type: 'warning' }
      };

  if (error) {
    message = error.message || (error.detail && error.detail.message);
    status = String(error.status || '');
    if (message) {
      ItilUtil.showToastr(message, 'error');
      return;
    }
    if(errorI18nMap[status]) {
      ItilUtil.showToastr(I18n.t(errorI18nMap[status].message), errorI18nMap[status].type);
      return;
    }
  }
  ItilUtil.showToastr(I18n.t(fallbackLocaleKey), 'error');
};

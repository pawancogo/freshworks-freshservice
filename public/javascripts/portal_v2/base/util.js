var LOCATIONS;
window.portalUtils = window.portalUtils || {};

if(PORTAL.name)
  PORTAL.name = unescapeHtml(PORTAL.name.replace(/&amp;/g,'&'));

portalUtils.KEYS = {
  BACKSPACE : 8,
  TAB       : 9,
  ENTER     : 13,
  ESCAPE    : 27,
  SPACE     : 32,
  END       : 35,
  LEFT      : 37,
  HOME      : 36,
  UP        : 38,
  RIGHT     : 39,
  DOWN      : 40,
  DELETE    : 46
};

portalUtils.EVENTS = {
	FOCUS     : 'focus',
	CLICK     : 'click',
	KEYUP     : 'keyup',
	KEYDOWN   : 'keydown',
	CHANGE    : 'change'
};

portalUtils.nonCharacterPress = [9,16,17,18,19,20,27,33,34,35,36,37,38,39,40,44,45,91,92,93,112,113,114,115,116,117,118,119,120,121,122,123];

portalUtils.eventsWithNameSpace = function(nameSpace) {
  var events = {};
  jQuery.each([ 'click', 'keyup', 'keydown', 'change' ], function(k,v){ events[v.toUpperCase()] = (v + nameSpace); });
  return events;
}

portalUtils.getURLParameter = function(sParam) {
  var sPageURL = window.location.search.substring(1);
  var sURLVariables = sPageURL.split('&');
  for (var i = 0; i < sURLVariables.length; i++) {
    var sParameterName = sURLVariables[i].split('=');
    if (sParameterName[0] === sParam)
    {
      return decodeURIComponent(sParameterName[1]);
    }
  }
}

/**
 * we are adding a safe fallback value, if the lastModified is negative
 * REF - FS-250779
 * @param {number} lastModified
 * @returns {number} - Returns the last modified time of the file.
 */
portalUtils.getLastFileModifiedTime = function(lastModified) {
    if (lastModified > 0) {
        return parseInt(lastModified, 10) / 1000;
    }
    return Date.now() / 1000;
}

// Shows Flash Messages in Toastr includes accessibility
function showFlashMessages() {
  if (PORTAL.flash && Object.keys(PORTAL.flash).length) {
    var flashMessages = Object.keys(PORTAL.flash).map(function(obj) {
      var msg = PORTAL.flash[obj];
      var customErrors = {
        notice: 'success',
        user: 'error'
      };
      if (customErrors[obj]) {
        if (obj === 'user') {
          msg = msg.base[0];
        }
        obj = customErrors[obj];
      }
      return {
        type: obj,
        message: msg
      };
    }).filter(function(obj) {
      return obj.message != null && obj.message != '';
    });
    if (flashMessages.length) {
      new FSToastr(flashMessages);
    }
    delete PORTAL.flash;
  }
}

function unescapeHtml(str) {
  return str
      .replace(/&lt;/g,'<')
      .replace(/&gt;/g,'>')
      .replace(/&quot;/g,'"')
      .replace(/&amp;/g,'&')
      .replace(/&#39;/g,"'");
 }

function unescapeSpecificValues(arrOfObj, keyNames) {
  if(!Array.isArray(arrOfObj)) {
    return;
  }
  
  arrOfObj.forEach(function(item) {
    keyNames.forEach(function(key){
      item[key] = unescapeHtml(item[key]);
    })
  });
  return arrOfObj;
}


function includesElement(array, element) {
  return array.some(function(item) {
    return item == element;
  });
}

// Sets the Page Name
function setPageName(ctx, ignoreTitle) {
  if (PAGE_NAME[ctx.routePath] !== undefined)
    DOC_BODY.setAttribute('page', PAGE_NAME[ctx.routePath]);
  showFlashMessages();
  updateNavStatus(ctx.pathname);
  triggerFSEvent({
    event: FSEVENTS.PAGECHANGE,
    detail: ctx
  });
  if(!ignoreTitle && I18n.translations[I18n.currentLocale()].portal.page_title[PAGE_NAME[ctx.routePath]])
    document.title = I18n.t('portal.page_title.' + PAGE_NAME[ctx.routePath], {portal_name: PORTAL.name, article_title: I18n.t('portal.nav.solutions')});

  var prevCtx = CURR_PAGE_CONTEXT && CURR_PAGE_CONTEXT.ctx;
  CURR_PAGE_CONTEXT = {};
  CURR_PAGE_CONTEXT.ctx = ctx;
  CURR_PAGE_CONTEXT.prevCtx = prevCtx;
  setRandomId();
}

function mimicPageChange(ctx) {
  setPageName(ctx);
  history.pushState(ctx.state, ctx.title, ctx.canonicalPath);
}

// Verify Page Access - For Non Logged In
function hasAccess(ctx) {
  if (!PORTAL.logged_in && !EXCL_UNAUTH.includes(ctx.pathname)) {
    var regex;
    for(var i=0; i<UNAUTH_PAGES.length; i++) {
      regex = new RegExp(UNAUTH_PAGES[i]);
      if(regex.test(ctx.pathname)) {
        page.redirect(PAGE_URLS.login);
        return false;
      }
    }
  }

  return true;
}

// Removing tooltip on pressing ESC
jQuery(document).off("keydown").on("keydown", "[data-fs-tooltip]", function(event) {
  if(event.keyCode === 27) {
    jQuery(this).blur();
  }
});

// Sets the active Nav item based on current page url
function updateNavStatus(pathname) {
  jQuery('#main-nav a').removeClass('active');
  for (var page in NAV_PAGE_MAP) {
    if (pathname.indexOf(page) === 0) {
      jQuery('#main-nav a.' + NAV_PAGE_MAP[page]).addClass('active').attr('aria-current', true);
      break;
    }
  }
}

/**
 * Function to initiate Timeago function.
 * Give data-timeago attribute as true and data-date attribute as date string.
 * Example:
 *      <time data-timeago="true" data-date="dateString">{{support_date_time_ago dateString}}</time>
 */
function executeTimeAgo() {
  var timeAgoInterval = setInterval(function() {
    var elements = document.querySelectorAll('[data-timeago="true"]');
    if (elements.length > 0) {
      for (var elem = 0; elem < elements.length; elem++) {
        var dateTime = elements[elem].getAttribute('data-date');
        var timeDiff = DateUtils.getTimeDiff(dateTime);
        var id = elements[elem].getAttribute('id'); 
        if(id === 'time_ago') {
          elements[elem].innerHTML = timeDiff;
        } else {
          elements[elem].innerHTML = I18n.t('portal.date_ago', { duration: timeDiff });          
        }
      }
    } else {
      clearInterval(timeAgoInterval);
    }
  }, TIME_CONSTANT);
}

/**
 * Round off to two digits
 * @param {number} num 
 */
function roundToTwo(num) {
  return +(Math.round(num + "e+2") + "e-2");
}

/**
 * Calculate readable file size
 * @param {number} filesize 
 */
function getFileSize(filesize) {
  var counter = 0,
    fileSizeName = [' B', ' KB', ' MB', ' GB', ' TB'];
  while (filesize > 1024) {
    filesize = roundToTwo(filesize / 1024);
    counter++;
  }
  return filesize + fileSizeName[counter];
}

/* 
  API Ajax call to server
  @options.getPageData - for wherever you need page data if available
*/
function performServerCall(options, neglectPromiseTimeout) {

  if(options.getPageData) {
    if(PAGE_DATA != null && Object.keys(PAGE_DATA).length && HTTP_STATUS < 400) {
      var data = PAGE_DATA;
      PAGE_DATA = null;
      return new Promise(function(resolve) {
        resolve(data);
      });
    } else if(HTTP_STATUS > 400){
      handleError({status: HTTP_STATUS});
      HTTP_STATUS = 0;
      PAGE_DATA = null;
      return new Promise(function(resolve, reject) {
        reject();
      });
    }
  }

  var isPageData = options.getPageData;
  delete options.getPageData;

  var jsonAjax = {
    dataType: 'json',
    type: 'POST'
  }

  for (var opt in options) {
    jsonAjax[opt] = options[opt];
  }

  if (jsonAjax.headers && !jsonAjax.headers['Content-Type'])
    jsonAjax.headers['Content-Type'] = 'application/json';

  if (options.url.startsWith(JOURNEY_SERVICE_API_PREFIX)) {
    if (!jsonAjax.headers) {
      jsonAjax.headers = {};
    }
    jsonAjax.headers['Accept-Language'] = I18n.locale;
  }

  if (options.url.startsWith(GUEST_ITILDESK_API_PREFIX) || options.url.startsWith(GUEST_JOURNEY_SERVICE_API_PREFIX)) {
    var queryParams = new URLSearchParams(window.location.search);
    const queryParamsObj = Object.fromEntries(queryParams.entries());


    if (queryParamsObj.token) {
      if (!jsonAjax.headers) {
        jsonAjax.headers = {};
      }
      jsonAjax.headers['Authorization'] = queryParamsObj.token || '';
    }
  }

  return new Promise(function(resolve, reject) {
    if (!navigator.onLine) {
      reject({ errorCode: "no_internet" });
    } else {
      var success = false;
      jsonAjax.success = function(data) {
        success = true;
        resolve(data);
      };
      jsonAjax.error = function(err) {
        if(isPageData) handleError(err);
        reject(err);
      };
      if (!neglectPromiseTimeout) {
        setTimeout(function() {
          if (!success)
            reject({ errorCode: "timeout" }); //Rejecting after PROMISE_TIMEOUT secs
        }, PROMISE_TIMEOUT);
      }
      jQuery.ajax(jsonAjax);
    }

  });
}

function handleError(err) {
  switch (err.status) {
    case 403:
      if (portal.page_type && portal.page_type === 'freshdesk'){
        jQuery('main').html(PAGES_TEMPLATES.iframe_not_supported());
      } else if (IS_ACCOUNT_SUSPENDED && SUBSCRIPTION_URL) {
        page.show(SUBSCRIPTION_URL);
      } else {
        var responseJSON = err.responseJSON;
        var message = responseJSON && responseJSON.message ? responseJSON.message : I18n.t('portal.message.forbidden');
        new FSToastr({
          message: message, 
          type: "error"
        }, true, true);
        if (PORTAL.is_guest_user) {
          notFound();
        } else {
          page.redirect(PAGE_URLS.home);
        }
      }
      break;
    case 401:
      new FSToastr({
        message: I18n.t('portal.message.unauthorised'), 
        type: "error"
      }, true, true);
      if (PORTAL.is_guest_user) {
        notFound();
      } else {
        page.redirect(PAGE_URLS.login);
      }
      break;
    case 404:
      notFound();
      break;
    case 500:
      jQuery('body').attr('page', 'internal_server_error');
      document.title = I18n.t('portal.internal_server_error.server_error_title');
      jQuery('main').html(PAGES_TEMPLATES.internal_server_error());
      break;
  }
}

// Profile Pic Letters Helpers 
function shift(number, shift) {
  return number * Math.pow(2, shift);
}

// Profile Pic Letters Helpers 
function unique_code(username) {
  var IMAGES_LENGTH = 5,
    hash = 0,
    unique_code;
  for (var i = 0; username[i]; i++) {
    hash = username[i].charCodeAt(0) + ((shift(hash, 5) - hash));
    hash %= IMAGES_LENGTH;
  }
  unique_code = hash % IMAGES_LENGTH;
  return unique_code;
}

//Portal V2 Image Handler
function fsImageHandler(source, avatar, type) {
	if (avatar) {
		var fallbackTypeClass = {
			'xsmall': 'user-avatar-fallback-xsmall',
			'small': 'user-avatar-fallback-small',
			'medium': 'user-avatar-fallback-medium',
			'large': 'user-avatar-fallback-large',
			'xlarge': 'user-avatar-fallback-xlarge',
			'xxlarge': 'user-avatar-fallback-xxlarge'
		};
		source.classList.add(fallbackTypeClass[type]);
		source.src = ASSET_PATH['avatar.svg'] || LOGIN['avatar.svg'];
	} else {
		source.src = ASSET_PATH['fallback.svg'] || LOGIN['fallback.svg'];
	}
	source.onerror = function(){ };
	return true;
}

//Error in Profile Image
function conv_imgerror(img) {
  img.src = "/assets/misc/profile_blank_thumb.gif";
}

function setRandomId() {
  CURR_RANDOM = Math.floor(Math.random() * 800 + 100);
}

function debounce(func, wait, contxt, immediate) {
  var timeout;
  return function() {
    var context = contxt || this,
      args = arguments;
    var later = function() {
      timeout = null;
      if (!immediate) func.apply(context, args);
    };
    var callNow = immediate && !timeout;
    clearTimeout(timeout);
    timeout = setTimeout(later, wait);
    if (callNow) func.apply(context, args);
  };
};

// Replica of template function from prototypejs for box integration.
function Template(template) {
  this.template = template.toString();
}

Template.prototype = {
  evaluate: function(object) {
    if (typeof object === 'object') {
      var keys = Object.keys(object);
      keys.forEach(function(key) {
        var searchString = '#{' + key + '}';
        if (this.template.indexOf(searchString)) {
          this.template = this.stringReplaceAll(this.template, searchString, object[key].toString());
        }
      }.bind(this));
      return this.template;
    }
    return this.template;
  },
  stringReplaceAll: function(string, source, destination) {
    return (string && typeof string === 'string') ? string.replace(new RegExp(source, 'g'), destination) : null;
  }
};
//Replica of each function from prototypejs for GDrive Integration
Array.prototype.each = function(callback) {
  this.forEach(callback);
};

/**
 * Get the URL parameters
 * source: https://css-tricks.com/snippets/javascript/get-url-variables/
 * @param  {String} url The URL
 * @return {Object}     The URL parameters
 */
var getParams = function(url) {
  var params = {};
  var parser = document.createElement('a');
  parser.href = url || window.location.href;
  var query = parser.search.substring(1);
  var vars = query.split('&');
  for (var i = 0; i < vars.length; i++) {
    var pair = vars[i].split('=');
    if (pair[0].length)
      params[pair[0]] = decodeURIComponent(pair[1]);
  }
  return params;
};


function getQueryString(obj) {
  return Object.keys(obj).map(function(key) {
    return encodeURIComponent(key) + '=' + encodeURIComponent(obj[key])
  }).join('&');
}

/**
 * Get Location Data from the Backend for Location form field.
 */
function getServiceItemLocations(args) {
  var url = API_URLS.locations;
  if(args !== undefined && args.isIframe){
    url = API_URLS.fd_integration.locations+'?' + args.iframe_query;
  } else if(PORTAL.is_guest_user) {
    url = API_URLS.guest_portal.locations;
  }
  return new Promise(function (resolve, reject) {
    if (LOCATIONS && (args === undefined || !args.avoidLocationCache)) {
      resolve(LOCATIONS);
    } else {
      performServerCall({
        url: url + ((args && args.workspaceId) ? '?workspace_id=' + args.workspaceId : ''),
        type: "GET"
      }).then(function (data) {
        LOCATIONS = data;
        resolve(LOCATIONS);
      }).catch(reject);
    }
  });
}

function frameLocationLFOptions(lookupLocations, choices, parent) {
  lookupLocations.forEach(function(location, k) {
      choices.push({
          id: location.metadata.id.toString(),
          value: location.metadata.id,
          text: location.metadata.name,
          depth: location.metadata.level,
          children: (location.children || []).map(function(child) { return child.metadata.id.toString() }),
          parent: (parent || 0).toString()
      });
      if (typeof(location.children) !== 'undefined') {
          frameLocationLFOptions(location.children, choices, location.metadata.id)
      }
  });
  return choices;
}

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

function invokeFroala(selector, options) {
  var froalaEditor = new FroalaEditor(selector, options);
  var container = froalaEditor.$box;
  var el = froalaEditor.$el.get(0);
  var target = document.querySelector(selector);

  // SetTimeout added to wait for Froala to complete the render
  setTimeout(function() {
    var bottomToolbar = container.find('.fr-second-toolbar');
    bottomToolbar.html(COMPONENT_TEMPLATES.froala_helptext());
  },0);  

  if(container.parents('form').get(0) !== undefined) {
    // Attaching Image IDs to the form
    var form = container.parents('form').get(0);
    var input = document.createElement('input');
    input.type = 'hidden';
    input.name = 'redactor_image_field';
    input.value = '[]';
    form.appendChild(input);

    var labels = [];
    document.querySelectorAll('label[for="' + target.id + '"]').forEach(function(label) {
      labels.push(label.innerText);
    });
    // Add keyboard shortcut help text to the aria-label for screen reader users
    // This announces how to access the toolbar (Alt+F10) and return focus (Esc)
    var froala_helptext = [I18n.t("portal.froala.focus_helptext"), I18n.t("portal.froala.return_focus_helptext")];
    labels = labels.concat(froala_helptext);

    el.setAria('label', labels.join(', '));

    if(target.getAttribute('aria-required') === 'true')
      el.setAria('required', true);
    
    /**
     * The aria-required attribute is not supported on a div element with the 
       default role 'generic'.
     * Since the div is a rich text editor, use role="textbox", to meet accessibility requirements
     */
    el.setAttribute('role', 'textbox');
  }

}

function getTimeFormat() {
  return PORTAL.logged_in ? USER_INFO.time_format : PORTAL.time_format;
}

function getDateFormat(format) {
  var date_format = jQuery('html').data('dateFormat');
  return DATE_FORMATS[date_format][format];
}

function getTime(date) {
  var formatMap = {
    '12h': 'hh:mmtt',
    '24h': 'HH:mm'
  }
  return Date.parse(date).toString(formatMap[getTimeFormat()]).toLowerCase();
}

//Escapes the Html executable strings
function escapeHtml (string) {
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

function moveArrayElement(array, fromIndex, toIndex) {
  var element = array[fromIndex];
  array.splice(fromIndex, 1);
  array.splice(toIndex, 0, element);
}

/* Use this function to generate unique id
 * Ref. https://stackoverflow.com/a/2117523/14647018
 */
function uuid() {
  return ([1e7]+-1e3+-4e3+-8e3+-1e11).replace(/[018]/g, c =>
    (c ^ crypto.getRandomValues(new Uint8Array(1))[0] & 15 >> c / 4).toString(16)
  );
}

function findValueFromPath(path, obj){
  return path.reduce(function(prev, curr){
    if(!prev || (prev[curr] !== "" && !prev[curr])) return null;
    return prev[curr];
  },obj)
}

function customTranslate(path, options={}, returnSafeStringObj=false){
  //?: 1. Find relevant translation from I18n.custom_translations in current locale
  //?: 2. If not found check in default locale's custom translation
  //?: 3. If not found in default locale then default translation -> I18n.t(path)
  let pathArr = path.split('.');
  let currentLocale = I18n.currentLocale();
  let currentLocaleValue = findValueFromPath(pathArr, I18n.custom_translations[currentLocale]);
  
  for(let placeholderKey in options.hash){
    if(!options.hash[placeholderKey]) options.hash[placeholderKey] = '';
  }

  if(currentLocaleValue || currentLocaleValue === ""){ //? If the value has been set empty
    //?: replace placeholders
    currentLocaleValue = I18n.interpolate(currentLocaleValue, options.hash);
    return returnSafeStringObj ? new Handlebars.SafeString(currentLocaleValue): unescapeHtml(new Handlebars.SafeString(currentLocaleValue).string); 
  }

  let defaultLocale = I18n.portal_primary_locale;
  if(currentLocale!==defaultLocale){
    let defaultLocaleValue = findValueFromPath(pathArr, I18n.custom_translations[defaultLocale]);
    if(defaultLocaleValue || defaultLocaleValue === ""){ //?If the default value has been set empty
      defaultLocaleValue = I18n.interpolate(defaultLocaleValue, options.hash);
      //?: replace placeholders and return safe string
      return  returnSafeStringObj ? new Handlebars.SafeString(defaultLocaleValue): unescapeHtml(new Handlebars.SafeString(defaultLocaleValue).string);
    }
  }
  //?: return safestring
  return I18n.t(path, options.hash); 
}

function isCardVisible(card) {
  if (card.isHidden) {
    return false;
  }

  if (card.visibilityCondition) {
    return new Function('return ' + card.visibilityCondition)();
  }

  if (card.hasOwnProperty('show')) {
    return card.show;
  }

  return true;
}
function toISOString(date) {
  var dateFormat = getDateFormat("datetime_placeholder");
  var ISOstring;

  /**
   * For us and non_us, the date formats are MM-DD-YYYY and DD-MM-YYYY respectively
   * For japan, the date format is the ISO 8601 format
   */
  if (dateFormat === 'DD-MM-YYYY') {
    ISOstring = date.split('-').reverse().join('-');
  } else if (dateFormat === 'MM-DD-YYYY') {
    var parts = date.split('-');
    ISOstring = parts[2] + '-' + parts[0] + '-' + parts[1];    
  } else {
    ISOstring = date;
  }

  // Concatenate the time string T00:00 to the derived ISO string so that it is treated as local time and not as UTC
  ISOstring += 'T00:00';

  return ISOstring;
}

function getCanonicalArticleLink(id, title){
  var articleLink = PAGE_URLS.solution_show + id;
  title = title.trim().replace(/[^a-zA-Z0-9]+/g, '-') //Replaces non-alphanumeric characters with hypen('-')
  return articleLink+'-'+title;
}

function initGlobalMethods() {

}

initGlobalMethods();



// Global Events
jQuery(document).ready(function() {
  jQuery('#page-main').on('click', '.breadcrumb-trigger', function() {
    jQuery(this).parent().attr('class', 'expanded');
  });
  // Event listener for SR freshdesk Iframe page expiry reload btn.
  jQuery("body").on("click", "#reload-iframe", function(e){
    var res = {action: 'expiry_reload'};
    parent.postMessage(res, portal.fd_domain);
  });
})

portalUtils.isRequestType = function(typeName) {
  return SR_TYPES.includes(typeName);
}

// This will replace prefix text of WS logo with image, once loaded
portalUtils.onWsLogoLoaded = function(elm){
  jQuery(elm).removeClass('invisible')
            .closest('.ws-icon').addClass('ws-image').removeClass('ws-logo ws-logo-loader')
            .find('.logo-name').remove();
}

// This will remove image loader background when there is an error in fetching image
portalUtils.onWsLogoError = function(elm) {
  jQuery(elm).closest('.ws-icon').removeClass('ws-logo-loader');
}

// Method to copy the given text to clipboard
portalUtils.copyToClipboard = function(text) {
  var tempEle = document.createElement("input");
  tempEle.value = text;
  document.body.appendChild(tempEle);
  tempEle.select();
  document.execCommand('copy');
  // remove the temp element for the copy
  document.body.removeChild(tempEle);
}

function showVAPortalWithTransition(element, searchValue) {
  //Push message to MFE - from_app_shell
  window.VABridgeUtils.publishMessage(searchValue);
  // Store the search value in data attribute on the container
  var container = document.getElementById('freddy-page');
  if (container && searchValue) {
    container.setAttribute('data-search-value', searchValue);
  }
  // Backward compatibility wrapper - delegates to VAPortalUtils
  return VAPortalUtils.showWithTransition(element);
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

function setCookie(name,value,expires_in_days,path){
  var exdate=new Date();
  exdate.setDate(exdate.getDate() + expires_in_days);
  var c_value=escape(value) + ((expires_in_days==null) ? "" : "; expires="+exdate.toUTCString()) + '; path=' + ( (path ==null) ? '/' : path);
  document.cookie=name + "=" + c_value;
}

function deleteCookie(name, path){
  setCookie(name,'',-1,path);
}


portalUtils.bindGlobalSearchEvents = function() {
  /**
   * Using .off() to remove any previously attached event handlers
   * as we invoke this method when any of the header or home page is loaded..
   * so on loading home page after header, the events will be duplicated for header search
   */
  var selectors = {
    homeInput: '#global-search-home',
    headerInput: '#header-search',
    headerMobileBtn: '#search-header-mobile',
    homeForm: '#search-form',
    headerForm: '#search-form-header'
  };

  // Click events
  $(selectors.homeInput + ',' + selectors.headerInput + ',' + selectors.headerMobileBtn)
    .off('click')
    .on('click', function(){
      GLOBAL_SEARCH && GLOBAL_SEARCH.open(this);
    });

  // Keyup events
  $(selectors.homeInput + ',' + selectors.headerInput)
    .off('keyup')
    .on('keyup', function (e) {
      if (portalUtils.nonCharacterPress.indexOf(e.keyCode) === -1) {
        GLOBAL_SEARCH && GLOBAL_SEARCH.open(this);
      }
    });

  // submit events
  $(selectors.homeForm + ',' + selectors.headerForm)
    .off('submit')
    .on('submit', function () {
      return false;
    });
}

function prefillFormData(options) {
  var params = getParams(location.search);
  
  for (var param in params) {
    params[param] = params[param].split('+').join(' ');
    // Sanitize the parameter value to prevent XSS (do this once)
    var sanitizedValue = DOMPurify.sanitize(params[param]);
    
    // Check all validation conditions in a single if statement
    if (!param.startsWith('cf_') || 
        !portalUtils.isValidParameterName(param) || 
        (sanitizedValue.length > 1000)) {
      continue;
    }
    
    var elem = document.querySelector(options.selectorPrefix + '[' + param + ']');
    if (elem) {
      elem.value = sanitizedValue;
      jQuery(elem).trigger('change');
    }
  }
}



// Parameter name validation utility
portalUtils.isValidParameterName = function(paramName) {
  if (typeof paramName !== 'string') {
    return false;
  }
  
  // Only allow alphanumeric characters, hyphens, and underscores
  // This prevents injection of JavaScript, CSS, or other dangerous attributes
  return /^[a-zA-Z0-9_-]+$/.test(paramName);
};

/**
 * Initialize read more/less functionality on an element
 * @param {HTMLElement} container - The element to apply readmore to
 * @param {Object} options - Optional configuration object
 * @param {number} options.collapsedHeight - Height when collapsed
 */
portalUtils.initReadMore = function(container, options={}) {
    var $container = jQuery(container);
    var collapsedHeight = options.collapsedHeight || 150;

  if ($container.height() > collapsedHeight) {
    $container.readmore({
      collapsedHeight: collapsedHeight,
      moreLink: '<a href="#" aria-hidden="true">' + I18n.t("portal.read_more") + '</a>',
      lessLink: '<a href="#" aria-hidden="true">' + I18n.t("portal.read_less") + '</a>',
      afterToggle: function(trigger, element, expanded) {
        /* If item description given as table with logo or text with image, expanded height calculated by readmore.js was not correct as the content was still getting hidden. So, calculating the height here during expand to view full content. */
        if (expanded) {
          jQuery(element).css('height', 'auto');
          var elementComputedHeight = window.getComputedStyle(element[0], null).getPropertyValue('height');
          var getHeightValueFromString = elementComputedHeight.replace(/[^-\d\.]/g, '');
          var elementHeightToNumber = parseInt(getHeightValueFromString, 10);
          jQuery(element).css({'height': elementHeightToNumber});
        }
      }
    });
  }
};

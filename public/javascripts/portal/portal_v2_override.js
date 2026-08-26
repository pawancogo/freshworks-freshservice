var LOCATIONS, IS_V2_SKINNED_PAGE = true;
window.portalUtils = window.portalUtils || {};

if(PORTAL.name) {
  PORTAL.name = unescapeHtml(PORTAL.name.replace(/&amp;/g,'&'));
}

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
    });
    new FSToastr(flashMessages);
    delete PORTAL.flash;
  }
}

// Sets the Page Name
function setPageName(ctx) {
  if (PAGE_NAME[ctx.routePath] !== undefined)
    DOC_BODY.setAttribute('page', PAGE_NAME[ctx.routePath]);
  showFlashMessages();
  updateNavStatus(ctx.pathname);
  triggerFSEvent({
    event: FSEVENTS.PAGECHANGE,
    detail: ctx
  });
  if (ctx.title != null) {
    document.title = ctx.title;
  }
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
        elements[elem].innerHTML = DateUtils.getTimeDiff(dateTime);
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
      new FSToastr({
        message: I18n.t('portal.message.forbidden'), 
        type: "error"
      }, true, true);
      page.redirect(PAGE_URLS.home);
      break;
    case 401:
      new FSToastr({
        message: I18n.t('portal.message.unauthorised'), 
        type: "error"
      }, true, true);
      page.redirect(PAGE_URLS.login);
      break;
    case 404:
      notFound();
      break;
    case 500:
      $('body').attr('page', 'internal_server_error');
      document.title = I18n.t('portal.internal_server_error.server_error_title');
      $('main').html(PAGES_TEMPLATES.internal_server_error());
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
function getServiceItemLocations() {
  return new Promise(function (resolve, reject) {
    if (LOCATIONS) {
      resolve(LOCATIONS);
    } else {
      performServerCall({
        url: API_URLS.locations,
        type: "GET"
      }).then(function (data) {
        LOCATIONS = data;
        resolve(LOCATIONS);
      }).catch(reject);
    }
  });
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

  let defaultLocale = I18n.defaultLocale;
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

function initGlobalMethods() {

}

initGlobalMethods();

jQuery(document).ready(function(){
  jQuery("#header-container .menu-container").attr("tabindex",-1).focus();
  setTimeout(function(){
    jQuery("#reply-to-change, #add-note-form").show();
    jQuery('#change-toolbar a:nth-child(1)').attr('href','javascript:void(0)');
  }, 500);

  jQuery('#change-toolbar a:nth-child(1)').on('click', function(e){
    e.preventDefault();
    jQuery("#add-note-form").attr("tabindex",-1).focus();
  });

  jQuery(window).on('popstate', function(event) {
    location.reload(true);
  });
});


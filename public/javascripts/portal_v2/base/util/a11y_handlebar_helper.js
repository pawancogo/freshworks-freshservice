/**
 * Handlebar custom helper with accessibility coverage.
 */

//Construct image tag with given entries as attributes
function imageTagConstructor(entries, type) {
  var src = entries['src'];
  var imgTag = '<img';
  if(typeof src === 'string' && src[0] === '/') {
    var fileName = src.split('/').pop();
    entries['src'] = ASSET_PATH[fileName] || LOGIN[fileName];
  }
  Object.keys(entries).forEach(function(key) {
      entries[key] = entries[key] || '';
      imgTag += ' ' + key +'="' + entries[key].replace(/"/g,'&quot;') + '"'
  });
  imgTag += '/>';
  return imgTag;
}

// Unescapes any HtmlEntities for any value
var unescapeHTMLEntities = (function() {
  var textArea = document.createElement('textarea');
  return function(message) {
    textArea.innerHTML = message;
    return textArea.value;
  };
})()

//Image tag helper with onerror functionality
Handlebars.registerHelper('image', function(options) {
  var hashEntries = options.hash;
  var localUserOptions = {
    'onerror': 'fsImageHandler(this)'
  };
  jQuery.extend(hashEntries, localUserOptions);
  return new Handlebars.SafeString(imageTagConstructor(hashEntries));
});

//Profile picture Handler
Handlebars.registerHelper('avatar', function(options) {
  var htmlElement = '';
  var hashEntries = options.hash;
  var username = hashEntries['name'];
  var type = hashEntries['type'] || 'medium';
  var localUserOptions = {
    'src': hashEntries['url'],
    'onerror': "fsImageHandler(this, true, '" + type + "')"
  };
  if(hashEntries['active'] || (hashEntries['alt'] && hashEntries['alt'] != "")) {
    localUserOptions['alt'] = hashEntries['alt'] ||  I18n.t('portal.aria.profile_picture');
  }
  else {
    localUserOptions['role'] = 'presentation';
  }
  jQuery.extend(hashEntries, localUserOptions);
  delete hashEntries['type'];
  if(hashEntries['url'] && hashEntries['url'] !== '') {
    delete hashEntries['name'];
    delete hashEntries['url'];
    delete hashEntries['active'];
    htmlElement = '<div class="user-profile-holder ' + type + '">' + imageTagConstructor(hashEntries, type) + '</div>';
  }
  else {
    if(typeof username === 'string' && username.trim().length) {
      var first_letter = (username.trim()[0]).toUpperCase();
      var classList = (hashEntries.class || "") + " avatar-text " + type + " profile-bg-"+unique_code(username);
      htmlElement+=  "<figure class='" + classList + "'>";
      htmlElement+= first_letter;
      htmlElement+="</figure>";
    }
    else {
      delete hashEntries['name'];
      delete hashEntries['url'];
      delete hashEntries['active'];
      htmlElement = '<div class="user-profile-holder ' + type + '">' + imageTagConstructor(hashEntries, type) + '</div>';
    }
  }
  return new Handlebars.SafeString(htmlElement);
});

Handlebars.registerHelper("currency_format", function(price) {
  return new Handlebars.SafeString((PORTAL && PORTAL.currency) + " " + price);
});

Handlebars.registerHelper("price", function(item) {
  var price = parseFloat(item.cost * parseInt(item.quantity || 1));
  return new Handlebars.SafeString(price.toFixed(2));
});

Handlebars.registerHelper("total_cost", function(items) {
  var total = 0;
  items.forEach(function(item) {
    if(item.cost) {
      total += parseFloat(item.cost * parseInt(item.quantity || 1));
    }
  });
  return new Handlebars.SafeString(total.toFixed(2));
});

Handlebars.registerHelper("journeyStatusPillClass", function(status) {
  if (["INITIATED", "IN_PROGRESS"].includes(status)) {
    return 'active';
  } else if (["FAILED", "CANCELLATION_IN_PROGRESS", "CANCELLED", "DELETION_IN_PROGRESS", "DELETED", "EXPIRED"].includes(status)) {
    return 'past';
  }

  return '';
});

Handlebars.registerHelper("journeyActivityItemPath", function(actionItem) {
  var taskType = actionItem.type.toLowerCase();

  if (taskType === 'plain') {
    taskType = 'task';
  }
  return `/support/journeys/requests/${actionItem.journey_request_id}/activities/${actionItem.display_id}/tasks/${actionItem.data && actionItem.data.display_id}/${taskType}`;
});

Handlebars.registerHelper("isOverdue", function(dueDate) {
  var now = Date.now();
  var dueTime = new Date(dueDate).getTime();

  return dueTime < now;
});

Handlebars.registerHelper("journeyTaskItemPath", function(taskItem, isGuestUser, isActivityInfo) {
  var taskType = isActivityInfo ? taskItem.type.toLowerCase() :  taskItem.task_type;
  var activityPath = isActivityInfo ? `/activities/${taskItem.display_id}` : '';
  var rootPath = isGuestUser ? '/support/guests/' : '/support/';
  var queryParams = new URLSearchParams(window.location.search);

  if (taskType === 'plain') {
    taskType = 'task';
  }

  var journeyRequestDisplayId = isActivityInfo ? taskItem.journey_request_id : taskItem.taskable_display_id;
  var taskDisplayId = isActivityInfo ? taskItem.data.display_id : taskItem.display_id;
  var taskPath = `journeys/requests/${journeyRequestDisplayId}${activityPath}/tasks/${taskDisplayId}/${taskType}`;

  var completeActionItemPath = `${rootPath}${taskPath}?${isGuestUser ? `token=${queryParams.get('token')}&` : ''}`;

  if (isActivityInfo) {
    completeActionItemPath += 'source=action_items'
  }

  return new Handlebars.SafeString(completeActionItemPath);
});

Handlebars.registerHelper('isCategoriesEmpty', function(categories) {
  if (!categories || categories.length === 0) {
    return true;
  }
  for (var i = 0; i < categories.length; ++i) {
    if (categories[i].folders_count !== 0) {
      return false;
    }
  }
  return true;
});


/* 
  API Render Logic:
    1. Return a custom unique html element which mentions for loading or something
    2. On API success, render the given template fn next to that unique element and remove the unique element
*/

Handlebars.registerHelper('renderFromApi', function(options){
  var optionHash = options.hash;
  var helperContainerId = 'api-helper-' + (CURR_RANDOM++);

  var serverCall = performServerCall(optionHash);

  serverCall.then(function(data) {
    var container = document.getElementById(helperContainerId);
    container.classList.remove('loading');
    container.classList.add('success');
    jQuery(container).html(options.fn(data));
  });

  serverCall.catch(function(error) {
    var container = document.getElementById(helperContainerId);
    container.classList.remove('loading');
    container.classList.add('error');
    jQuery(container).html(options.fn({error: error}));
    console.log(error);
  });

  return '<div id="' + helperContainerId + '" class="api-helper loading"></div>';
});



// Pagination helper - for portal customisation
Handlebars.registerHelper('paginate', function(options) {
  var optionHash = options.hash;
  var pageno = optionHash.params.page || (getParams(CURR_PAGE_CONTEXT.ctx.path)).page || 1;
  new FsPagination({
    pageno: parseInt(pageno),
    ulId: optionHash.id,
    urlKey: optionHash.list,
    perPage: optionHash.perPage,
    navId: optionHash.paginationContainer,
    tmpl: options.fn,
    liClass: optionHash.liClass,
    filterOpts: optionHash.params,
    urlConst: optionHash.url_const
  });
  
  if(optionHash.showInlineLoader)
      return '<ul id="' + optionHash.id + '" class="' + (optionHash.class || '')  +'">' + options.fn({loading: true}) + '</ul>';
    else
      return '<ul id="' + optionHash.id + '" class="' + (optionHash.class || '')  +'"></ul>';

});

Handlebars.registerHelper('authtoken', function() {
  var input = document.createElement('input');
  input.type = 'hidden';
  input.name = document.getElementsByName('csrf-param')[0].content;
  input.value = document.getElementsByName('csrf-token')[0].content;

  return ('<input name="utf8" type="hidden" value="✓">' + input.outerHTML);
});

Handlebars.registerHelper('timediff', function(plannedStartDate) {
	var startDate = new Date(plannedStartDate);
	var curDate = new Date();
	var timeDiff = DateUtils.getTimeDiff(plannedStartDate);
	if (curDate.getTime() > startDate.getTime()) {
		timeDiff = I18n.t('portal.date_ago', { duration: timeDiff });
	}
	else {
		timeDiff = 'in ' + timeDiff;
	}
  return new Handlebars.SafeString(timeDiff);
});

Handlebars.registerHelper('support_date_time_ago', function(date) {
    var response = date;
    if(typeof DateUtils === "object"){
        response = DateUtils.getTimeDiff(date);
    }
    return new Handlebars.SafeString(response);
});

Handlebars.registerHelper('user_reported', function(user_name, date) {
    var response;
    var duration;
    if(typeof DateUtils === "object"){
        duration = DateUtils.getTimeDiff(date);
    }
    duration = I18n.t('portal.date_ago', { duration: duration } );
    response = I18n.t('portal.user_reported', { user_name: user_name, created_at: date, duration: duration } );
    return new Handlebars.SafeString(response);
});

Handlebars.registerHelper('user_said', function(user_name, date) {
    var response;
    var duration;
    if(typeof DateUtils === "object"){
        duration = DateUtils.getTimeDiff(date);
    }
    duration = I18n.t('portal.date_ago', { duration: duration } );
    response = I18n.t('portal.user_said', { user_name: user_name, created_at: date, duration: duration } );
    return new Handlebars.SafeString(response);
});

Handlebars.registerHelper("cc_email", function(text, type){
    var response = {};
    var nameIndex = text.indexOf("<");
    if(nameIndex > 0){
        response.name = text.substr(0,nameIndex).trim();
        response.email = text.substr(nameIndex+1, text.length-nameIndex-2);
    }else{
        nameIndex = text.indexOf("@");
        response.name = text.substr(0,nameIndex);
        response.email = text;
    }
    return response[type];
});

Handlebars.registerHelper('escapeMarkupRender', function(escape, html_to_render) {
  return (escape) ? new Handlebars.SafeString(html_to_render) : html_to_render;
});

Handlebars.registerHelper('parseHTMLText', function(html_code) {
  var tempHTMLDoc = new DOMParser().parseFromString(html_code, 'text/html'); // Safely parse the HTML string
  return tempHTMLDoc.body.textContent.trim();
});

Handlebars.registerHelper('restrictAttachments', function(notes) {
  if(notes.length) {
    return notes.map(function(note) {
      note['attachments'] = note['attachments'].concat(note['cloud_files']);
      note['attachmentDelete'] = USER_INFO.user_id == note.user.id;
      return note;
    });
  }
  else {
    if(Object.keys(notes).length) {
      notes['attachments'] = notes['attachments'].concat(notes['cloud_files']);
      notes['attachmentDelete'] = USER_INFO.user_id == notes.user.id;
      return notes;
    }
  }
});

Handlebars.registerHelper('dateUtil', function() {
  var utilName = arguments[0];
  var args = ([].slice.call(arguments)).splice(1, arguments.length);
  if(typeof utilName === 'string' && DateUtils[utilName] !== undefined)
    return DateUtils[utilName].apply(DateUtils, args);
});

Handlebars.registerHelper('raw-helper', function(options) {
  return options.fn();
});

Handlebars.registerHelper('breadcrumbArray', function(array) {
  var resultArr = [];
  for(var i=1; i<array.length-1; i++) {
    resultArr.push(array[i]);
  }
  return resultArr;
});

Handlebars.registerHelper('lastElement', function(array) {
  var element = array[array.length - 1];
  return element && element.content;
});

Handlebars.registerHelper('inlinePartial', function(name, options) {
  if(Handlebars.partials[name] === undefined) {
    Handlebars.registerPartial(name, Handlebars.compile(options.fn()))
  }
});

/**
 * To unscape any html entities from any value 
 * 
 * @param  {String} currentValue Value to unescape
 * @return {String}               unescaped value
 */
 Handlebars.registerHelper('unescapeHTMLEntities', function(currentValue) {
  if (!currentValue) return currentValue;
  return unescapeHTMLEntities(currentValue);
});

Handlebars.registerHelper('customTranslate', function(path,options={}){
  return customTranslate(path, options, true);
})


Handlebars.registerHelper('getBreadcrumbs', function(breadcrumbs, type){
  if(type === 'dropdown')
    return breadcrumbs.splice(1, breadcrumbs.length-3);
  else if(type === 'last')
    return breadcrumbs.splice(-2);
});

Handlebars.registerHelper('getArticleLink', function(article){
  return getCanonicalArticleLink(article.id, article.title || article.name);
})

Handlebars.registerHelper('removeSpaces', function(input) {
  return (typeof input === 'string') ? input.replace(/\s+/g, '') : input;
});
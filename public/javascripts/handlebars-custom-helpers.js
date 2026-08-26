
/**
 * @author: Vignesh Kumar <vignesh.kumar@freshworks.com>
 *
 * Contains all custom Handlebars helpers created via 'registerHelper' function,
 * in addition to those available in './handlebars-helpers.js'
 */

var custom_helper = {
  falsey_keywords: ['none', 'nil', 'nope', 'no', 'nada', '0', 'false'],

  date: function(offset) {
      if (!(this instanceof custom_helper.date)) return new custom_helper.date(offset);
      this._changed = {};
      this.date = new Date(offset);
  },

  setSymbol: function(){
    if (typeof this._Symbol !== 'function') {
      this._Symbol = function _Symbol(name) {
          return name;
      };
      this._Symbol.nonNative = true;
    }

    this.STATE_PLAINTEXT = this._Symbol('plaintext');
    this.STATE_HTML = this._Symbol('html');
    this.STATE_COMMENT = this._Symbol('comment');
    this.ALLOWED_TAGS_REGEX = /<(\w*)>/g;
    this.NORMALIZE_TAG_REGEX = /<\/?([^\s\/>]+)/;
  },

  normalize_tag:function(tag_buffer) { 
      var match = this.NORMALIZE_TAG_REGEX.exec(tag_buffer);
      return match ? match[1].toLowerCase() : null;
  },

  striptags_internal: function (html, context) {
      var allowable_tags = context.allowable_tags;
      var tag_replacement = context.tag_replacement;
      var state = context.state;
      var tag_buffer = context.tag_buffer;
      var depth = context.depth;
      var in_quote_char = context.in_quote_char;
      var output = '';
      for (var idx = 0, length = html.length; idx < length; idx++) {
          var char = html[idx];
          if (state === this.STATE_PLAINTEXT) {
              switch (char) {
                  case '<':
                      state = this.STATE_HTML;
                      tag_buffer += char;
                      break;
                  default:
                      output += char;
                      break;
              }
          } else if (state === this.STATE_HTML) {
              switch (char) {
                  case '<': // ignore '<' if inside a quote
                      if (in_quote_char) {
                          break;
                      } // we're seeing a nested '<'
                      depth++;
                      break;
                  case '>': // ignore '>' if inside a quote
                      if (in_quote_char) {
                          break;
                      } // something like this is happening: '<<>>'
                      if (depth) {
                          depth--;
                          break;
                      } // this is closing the tag in tag_buffer
                      in_quote_char = '';
                      state = this.STATE_PLAINTEXT;
                      tag_buffer += '>';
                      if (allowable_tags.has(this.normalize_tag(tag_buffer))) {
                          output += tag_buffer;
                      } else {
                          output += tag_replacement;
                      }
                      tag_buffer = '';
                      break;
                  case '"':
                  case '\'': // catch both single and double quotes
                      if (char === in_quote_char) {
                          in_quote_char = '';
                      } else {
                          in_quote_char = in_quote_char || char;
                      }
                      tag_buffer += char;
                      break;
                  case '-':
                      if (tag_buffer === '<!-') {
                          state = this.STATE_COMMENT;
                      }
                      tag_buffer += char;
                      break;
                  case ' ':
                  case '\n':
                      if (tag_buffer === '<') {
                          state = this.STATE_PLAINTEXT;
                          output += '< ';
                          tag_buffer = '';
                          break;
                      }
                      tag_buffer += char;
                      break;
                  default:
                      tag_buffer += char;
                      break;
              }
          } else if (state === this.STATE_COMMENT) {
              switch (char) {
                  case '>':
                      if (tag_buffer.slice(-2) == '--') { // close the comment
                          state = this.STATE_PLAINTEXT;
                      }
                      tag_buffer = '';
                      break;
                  default:
                      tag_buffer += char;
                      break;
              }
          }
      } // save the context for future iterations
      context.state = state;
      context.tag_buffer = tag_buffer;
      context.depth = depth;
      context.in_quote_char = in_quote_char;
      return output;
  },

  html_sanitize: function(str) {
    this.setSymbol();
    if (!custom_helper.isString(str)) return '';
    return custom_helper.striptags(str).trim();
  },

  striptags: function(html, allowable_tags, tag_replacement) {
      html = html || '';
      allowable_tags = allowable_tags || [];
      tag_replacement = tag_replacement || '';
      var context = custom_helper.init_context(allowable_tags, tag_replacement);
      return custom_helper.striptags_internal(html, context);
  },

  init_context: function(allowable_tags, tag_replacement) {
      allowable_tags =custom_helper.parse_allowable_tags(allowable_tags);
      return {
          allowable_tags: allowable_tags,
          tag_replacement: tag_replacement,
          state: this.STATE_PLAINTEXT,
          tag_buffer: '',
          depth: 0,
          in_quote_char: ''
      };
  },

  parse_allowable_tags: function(allowable_tags) {
      var tag_set = new Set();
      if (typeof allowable_tags === 'string') {
          var match = void 0;
          while (match = this.ALLOWED_TAGS_REGEX.exec(allowable_tags)) {
              tag_set.add(match[1]);
          }
      } else if (typeof allowable_tags.forEach === 'function') { // IE11 compatible
          allowable_tags.forEach(tag_set.add, tag_set);
      }
      return tag_set;
  },

  isString: function(str) {
    return str != null && typeof str === 'string';
  },
  
  isObject: function(val){
    return val != null && Object.prototype.toString.call(val) == "[object Object]";
  },

  isNumber: function(input) {
    return typeof input === 'number' || Object.prototype.toString.call(input) === '[object Number]';
  },

  value:function (val, context, options) {
    if (this.isOptions(val)) {
        return this.value(null, val, options);
    }
    if (this.isOptions(context)) {
        return this.value(val, {}, context);
    }
    if (this.isBlock(options)) {
        return !!val ? options.fn(context) : options.inverse(context);
    }
    return val;
  }, 

  isBlock: function(options) {
    return this.isOptions(options) && typeof options.fn === 'function' && typeof options.inverse === 'function';
  },

  isOptions: function(options) {
    return this.isObject(options) && this.isObject(options.hash);
  },

  falsey: function (val, keywords) {
      if (!val) return true;
      if (Array.isArray(val) || typeof(val) === 'arguments') {
          return !val.length;
      }
      if (typeof(val) === 'object') {
          return !Object.keys(val).length;
      }
      var arr = !keywords ? this.falsey_keywords : this.arrayify(keywords);
      return arr.indexOf(val.toLowerCase ? val.toLowerCase() : val) !== -1;
  },

  arrayify: function(arr) {
      if (typeof arr === 'undefined') {
          return [];
      }
      if (typeof arr === 'string') {
          return [arr];
      }
      return arr;
  },

  fn: function(val, context, options) {
    if (this.isOptions(val)) {
        return this.fn('', val, options);
    }
    if (this.isOptions(context)) {
        return this.fn(val, {}, context);
    }
    return this.isBlock(options) ? options.fn(context) : val;
  },

  capitalize: function(str) {
      if (!this.isString(str)) return '';
      return str.charAt(0).toUpperCase() + str.slice(1);
  },

  createAlias: function(alias, helper) {
      Handlebars.registerHelper(alias, function() {
          return helper.apply(this, arguments);
      });
  },

  isApp: function(thisArg) {
      return this.isObject(thisArg) && this.isObject(thisArg.options) && this.isObject(thisArg.app);
  },

  context: function(thisArg, locals, options) {
      if (this.isOptions(thisArg)) {
          return custom_helper.context({}, locals, thisArg);
      } // ensure args are in the correct order
      if (this.isOptions(locals)) {
          return custom_helper.context(thisArg, options, locals);
      }
      var appContext = this.isApp(thisArg) ? thisArg.context : {};
      options = options || {}; // if "options" is not handlebars options, merge it onto locals
      if (!this.isOptions(options)) {
          locals = Object.assign({}, locals, options);
      } // merge handlebars root data onto locals if specified on the hash
      if (this.isOptions(options) && options.hash.root === true) {
          locals = Object.assign({}, options.data.root, locals);
      }
      var context = Object.assign({}, appContext, locals, options.hash);
      if (!this.isApp(thisArg)) {
          context = Object.assign({}, thisArg, context);
      }
      if (this.isApp(thisArg) && thisArg.view && thisArg.view.data) {
          context = Object.assign({}, context, thisArg.view.data);
      }
      return context;
  }
};

/**
 * Link creation helper
 * --------------------
 * @param  {String} text     Link text
 * @param  {Object} options  Options liks href, class, etc.,
 * @return {String}          Anchor element HTML string
 * @usage  
 *     {{{link "See more..." href=story.url class="story"}}}
 */
Handlebars.registerHelper('link', function(text, options) {
  var attrs = [];
  for (var prop in options.hash) {
      attrs.push(Handlebars.escapeExpression(prop) + '="' + Handlebars.escapeExpression(options.hash[prop]) + '"');
    }
  return new Handlebars.SafeString(
      "<a " + attrs.join(" ") + ">" + Handlebars.escapeExpression(text) + "</a>"
    );
});

/**
 * Debugging helper
 * ------------
 * @param  {String | Object} optionalValue  Value to be viewed in browser console
 * @return {Void}
 * @usage
 *     {{debug}}
 *     {{debug someContext.someValue}}
 */
Handlebars.registerHelper("debug", function(optionalValue) {
  console.group && console.groupCollapsed('===> HBS Debugger');
    console.info("Current Context : ");
    console.info(this);
    if (optionalValue !== undefined) {
      console.info("Value :");
      console.info(optionalValue);
    }
    console.groupEnd && console.groupEnd();
});

/**
 * I18n translation helper
 * -----------------------
 * @param  {String} key  Translation key in dotted notation
 * @return {String}      Translated string equivalent for the given key from {locale}.yml
 * @usage                {{I18n "js_translations.enter_characters" char_count="10" }}
 * @condition            The top level parent of the given key has to be an entry in 'config/i18n-js.yml' file !!
 */
Handlebars.registerHelper('I18n', function(key, options) {
  return key && I18n.t(key, options.hash);
});

// Alias for I18n
Handlebars.registerHelper('translate', function(key, options) {
  return key && I18n.t(key, options.hash);
});

/**
 * Test a value and return a "yes" or "no" argument based on the result.
 *
 * @param {*} test Value to test for truthiness
 * @param {string} yes Value to return when test is truthy
 * @param {string} no Value to return when test is falsy
 */
Handlebars.registerHelper('ternary', function(test, yes, no) {
    return (typeof test === 'function' ? test.call(this) : test) ? yes : no;
});

/**
 * JS port of Rails 'view_icon' method
 * 
 * @param  {Object} item    Model object
 * @param  {Object} options Optional values for class, size, etc.,
 * @return {String}         HBS Safe HTML string with item icon
 */
Handlebars.registerHelper('view_icon', function(item, options) {
    var profileClass = options.hash['profile_class'] || 'preview_pic';
    var profileSize = options.hash['profile_size']  || 'thumb';
    var name = item['name'];
    var $el = null;
    if(item['icon_url']){
        $el = jQuery('<img/>').attr({ 'src': item['icon_url'] });
    } else {
        $el = jQuery('<span/>').attr({ 'class': item['icon_name'] || 'default_services', 'title': name });
    }
    var $wrapDiv = jQuery('<div/>').attr({ 'class': profileClass, 'size_type': profileSize });
    $wrapDiv.append($el);
    return new Handlebars.SafeString($wrapDiv[0].outerHTML);
});

/**
 * To mark any checkbox as checked  
 * 
 * @param  {Boolean} currentValue Value to check
 * @return {String}               Checked attribute string if truthy, empty string otherwise
 */
Handlebars.registerHelper('checked', function(currentValue) {
    return new Handlebars.SafeString(currentValue ? " checked" : "");
});

/**
 * To mark any element as disabled
 *
 * @param  {Boolean} currentValue Value to test
 * @return {String}               Disabled attribute string if truthy, empty string otherwise
 */
Handlebars.registerHelper('disabled', function(currentValue) {
    return new Handlebars.SafeString(currentValue ? " disabled" : "");
});

/**
 * To mark any element as disabled
 *
 * @param  {Boolean} currentValue Value to test
 * @return {String}               Disabled attribute string if truthy, empty string otherwise
 */
Handlebars.registerHelper('selected', function(currentValue) {
    return new Handlebars.SafeString(currentValue ? "selected" : "");
});


/**
 * Render Dynamic Partial helper
 * -----------------------------
 * @param  render_partial {String} Should pass partial name as string
 * @return {String}      Returns partial
 * @usage                {{render_partial partialName }}
 * @condition            1. Should send the list of templates to be used from the parent template as data.
                         2. The key should be 'templates' when sending from parent.
*/
Handlebars.registerHelper('render_partial', function(partial_to_render, context) {
    return this.templates && new Handlebars.SafeString(this.templates[partial_to_render](this.template_data || {}));
});

Handlebars.registerHelper('safe_string', function(html_to_render, context) {
  return new Handlebars.SafeString(html_to_render);
});

/**
* Object key lookup helper
* -------------------------
* @param  {Object} obj Lookup object
* @param  {String} key Lookup key
* @return {Any}        Matching value
*/
Handlebars.registerHelper('lookup', function(obj, key) {
  return obj && obj[key];
});

Handlebars.registerHelper('profile_image', function(username,user_img_url,asset_host_url,more_classes,profile_size) {
  more_classes = typeof(more_classes) == "string" ? more_classes : "";
  profile_size = profile_size || 'thumb';
  var output ="<div class='user-pic-thumb image-lazy-load "+ more_classes +"'> ";
  if(user_img_url){
    output+=  "<img src='"+asset_host_url+"/images/portal/conv-ui/user_avatar_dark.svg' onerror='imgerror(this)' class='"+ profile_size +"' rel='lazyloadimage'  data-src='"+  user_img_url +"' /> ";
  }
  else{
    var first_letter = (username.trim()[0]).toUpperCase();
    if (first_letter >= "A" && first_letter <= "Z"){
      output+=  "<div class='"+profile_size +" avatar-text circle text-center profile-bg-"+unique_code(username)+"'>";
      output+= first_letter;
      output+="</div>"
    }
    else{
      output += "<img src='"+asset_host_url+"/images/portal/conv-ui/user_avatar_dark.svg' onerror='imgerror(this)' class='"+profile_size+"' />";
    }
  }
  output +="</div>";
  return new Handlebars.SafeString(output);
});

Handlebars.registerHelper('conv_profile_image', function(username,user_img_url,more_classes) {
  more_classes = typeof(more_classes) == "string" ? more_classes : "";
  var output ="<div class='user-pic-thumb "+ more_classes +"'> ";
  if(user_img_url != "false"){
    output+=  "<img src='" + user_img_url + "' onerror='conv_imgerror(this)' class='" + more_classes + "' /> ";
  }
  else{
    var first_letter = (username.trim()[0]).toUpperCase();
    if (first_letter >= "A" && first_letter <= "Z"){
      output+=  "<div class='avatar-text circle text-center profile-bg-"+unique_code(username)+"'>";
      output+= first_letter;
      output+="</div>"
    }
    else{
      output += "<img src='" + user_img_url + "' onerror='conv_imgerror(this)' /> ";
    }
  }
  output +="</div>";
  return new Handlebars.SafeString(output);
});

Handlebars.registerHelper('to_emails', function(emails, type){
  var output = "", val, index;
  for (var i = 0; i < emails.length;i++) {
    output += ", ";
    index = emails[i].indexOf("<");
    if (type == "name") {
      val = emails[i].substr(0,index).trim();
    } else {
      val = index >= 0? emails[i].substr(index+1, emails[i].length-index-2) : emails[i];
    }
    output += val;
  }
  return new Handlebars.SafeString(output.slice(1));
}); 

Handlebars.registerHelper("getDateFormat", function(dateFormat) {
  return getDateFormat(dateFormat).toUpperCase();
})

Handlebars.registerHelper("timeago", function(date){
  var days_ago = moment(date,"YYYY-MM-DDTHH:mm:ssZ").fromNow();
  var tooltip_title = moment(date).format('MMMM Do YYYY, ' + current_user_time_format['moment']);
  return new Handlebars.SafeString(
    "<span class='timeago' title='"+ tooltip_title +"' data-livestamp ='"+ date +"'>"+ days_ago +"</span>");
});

Handlebars.registerHelper("formatDate", function(datetime, formatType ,show_time) {
  var format = jQuery("html").data("dateFormat");
  var return_date="";
  if (moment && datetime) {
    if(datetime.length > 20)
        datetime = datetime.substr(0,19);
    return_date = moment(datetime).format(DATE_FORMATS[format][formatType]);
    if(show_time)
      return_date += ' ' + moment(datetime).format(current_user_time_format['moment']);
    return return_date
  }
  else {
    return datetime;
  }
});

// TODO: Move this inside Portal V2 helpers
Handlebars.registerHelper("dateFormat", function(options) {
  return getFormatedDate(options.hash);
});

Handlebars.registerHelper("arrayConcat", function(array1, array2) {
  return array1.concat(array2);
});


Handlebars.registerHelper("fsAttachments", function(attachments, requesterId, hideDelete, customOptions) {
  if(typeof FSAttachments === 'function') {
    var fs = new FSAttachments(true);
    return new Handlebars.SafeString(fs.getHTMLDOM({list : attachments.map(function(attachment) {
      var fullName = attachment.content_file_name || attachment.name;
      var nameArr = fullName.split('.');
      var name = nameArr[0];
      var ext = nameArr[nameArr.length-1];
      var downloadBasePath, deleteBasePath;
      
      if (customOptions && (typeof customOptions === 'string')) {
        try {
          customOptions = JSON.parse(customOptions);
        } catch (err) {
          customOptions = null;
        } 
      }
      if (customOptions && customOptions.hash) {
        downloadBasePath = customOptions.hash.downloadBasePath;
        deleteBasePath = customOptions.hash.deleteBasePath;
      }

      return {
        dataId: attachment.id,
        name: escapeHtml(name),
        ext: (nameArr.length > 1) ? ('.' + ext) : false,
        fullName: escapeHtml(fullName),
        deleteVisible: (USER_INFO && requesterId == USER_INFO.user_id) && !hideDelete,
        size: attachment.provider ? CLOUD_CONSTANT[attachment.provider] : getFileSize(attachment.content_file_size),
        deleteUrl: deleteBasePath || (attachment.attachment_url && '/api/_/cloud_files'),
        cloudUrl: attachment.attachment_url,
        readOnly: true,
        lastModified: attachment.last_modified_at,
        customOptions: customOptions || {},
        hasAccess: attachment.has_access,
        downloadBasePath: downloadBasePath,
      }
      })
    }));
  }
});

// Portal V2: returns the appropriate download URL for an attachment rendered by `fsAttachments`
Handlebars.registerHelper("attachmentDownloadUrl", function(attachment) {
  attachment = attachment || {};

  var cloudUrl = attachment.cloudUrl;
  if (cloudUrl) return cloudUrl;

  var dataId = attachment.dataId;
  var downloadBasePath = attachment.downloadBasePath;
  if (downloadBasePath) {
    return downloadBasePath + '/' + dataId;
  }

  return '/helpdesk/attachments/' + dataId;
});

Handlebars.registerHelper("diffBetweenDates", function(datetime1, datetime2) {
  datetime1 = moment(datetime1);
  datetime2 = moment(datetime2);
  return datetime1.diff(datetime2);
});

Handlebars.registerHelper("differenceBetweenDates", function(datetime1, datetime2) {
  datetime1 = Date.parse(datetime1);
  datetime2 = Date.parse(datetime2);
  return datetime1 - datetime2;
});

/**
 * Multiple String appends
 * --------------------
 * @param  {String} text     All the Strings to be concatenated
 * @return {String}          Concatenated String
 * @usage  
 *     {{concat "firstString" "secondString" "thirdString" "...so on"}}
 */
Handlebars.registerHelper('concat', function() {
  var outStr = '';
  for(var arg in arguments){
      if(typeof arguments[arg]=='string'){
          outStr += arguments[arg];
      }
  }
  return outStr;
});


Handlebars.registerHelper('toString', function(arg) {
  var outStr = arg.toString();
  return outStr;
});

Handlebars.registerHelper("currency", function(price) {
  return portal_info.currency + " " + price;
});

Handlebars.registerHelper("fs_time_format", function(format) {
  return current_user_time_format[format];
});

Handlebars.registerHelper("filesize", function(bytes, decimals) {
  decimals = (typeof decimals == "number")?decimals:2;
  var sizes = ['Bytes', 'KB', 'MB', 'GB', 'TB'];
    if (bytes == 0) {
    return '0 Byte';
  } else {
      var i = parseInt(Math.floor(Math.log(bytes) / Math.log(1024)));
      return parseFloat(bytes / Math.pow(1024, i)).toFixed(decimals) + ' ' + sizes[i];
  }
});

/**
 * To unscape html from any value 
 * 
 * @param  {String} currentValue Value to unescape
 * @return {String}               unescaped value
 */
Handlebars.registerHelper('unescapeHtml', function(currentValue) {
    return String.prototype.unescapeHTML ? (currentValue + "").unescapeHTML() : (currentValue + "").fs_unescapeHTML();
});

Handlebars.registerHelper('withBraces', function(value) {
    return "{{" + value + "}}"
});

Handlebars.registerHelper("getSurveySmileyClass", function(code, surveyCount) {
  var TWO_THREE_POINT_SURVEY_CODES = {
      101 : "csat_101",
      201 : "csat_201",
      301 : "csat_302"
    },
  FOUR_FIVE_POINT_SURVEY_CODES = {
    101 : "csat_101",
    102 : "csat_102",
    201 : "csat_201",
    301 : "csat_301",
    302 : "csat_302"
  }

  if(surveyCount > 3){
    return FOUR_FIVE_POINT_SURVEY_CODES[code];
  }
  else{
    return TWO_THREE_POINT_SURVEY_CODES[code];
  }

});


/* default handlebar methods*/
Handlebars.registerHelper("length", function(value) {
    if (custom_helper.isObject(value)) {
        value = Object.keys(value);
    }
    if (typeof value === 'string' || Array.isArray(value)) {
        return value.length;
    }
    return 0;
});

Handlebars.registerHelper("last", function(value, n) {
    if (!Array.isArray(value) && typeof value !== 'string') {
        return '';
    }
    if (!custom_helper.isNumber(n)) {
        return value[value.length - 1];
    }
    return value.slice(-Math.abs(n));
});

/**
 * This helper function is used to get the first N elements from an array or string
 * --------------------
 * @param  {Array or String}  value    The array or string from which to get the first N elements
 * @param  {Number}           n        The number of elements to be returned
 * @return {Array or String}           The first N elements from the input array or string
 * @usage
 *     {{getFirstNElements arrayName numberOfElements}}
 *     {{getFirstNElements stringName numberOfElements}}
 */
Handlebars.registerHelper("getFirstNElements", function(value, n) {
  if (!Array.isArray(value) && typeof value !== 'string') {
      return value;
  }
  if (!Number.isInteger(n)) {
      return value;
  }
  return value.slice(0, n);
});


Handlebars.registerHelper("default", function() {
    for (var i = 0; i < arguments.length - 1; i++) {
        if (arguments[i] != null) return arguments[i];
    }
    return '';
});

Handlebars.registerHelper("eq", function(a, b, options) {
    if (arguments.length === 2) {
        options = b;
        b = options.hash.compare;
    }
    return custom_helper.value(a === b, this, options);
});

Handlebars.registerHelper("gt", function(a, b, options) {
    if (arguments.length === 2) {
        options = b;
        b = options.hash.compare;
    }
    return custom_helper.value(a > b, this, options);
});

Handlebars.registerHelper("lt", function(a, b, options) {
    if (arguments.length === 2) {
        options = b;
        b = options.hash.compare;
    }
    return custom_helper.value(a < b, this, options);
});

Handlebars.registerHelper("gte", function(a, b, options) {
    if (arguments.length === 2) {
        options = b;
        b = options.hash.compare;
    }
    return custom_helper.value(a >= b, this, options);
});

Handlebars.registerHelper("isTruthy", function(val, options) {
    return custom_helper.value(!custom_helper.falsey(val), this, options);
});

Handlebars.registerHelper("isnt", function(a, b, options) {
    if (arguments.length === 2) {
        options = b;
        b = options.hash.compare;
    }
    return custom_helper.value(a != b, this, options);
});

Handlebars.registerHelper("lte", function(a, b, options) {
  if (arguments.length === 2) {
      options = b;
      b = options.hash.compare;
  }
  return custom_helper.value(a <= b, this, options);
});

Handlebars.registerHelper("not", function(val, options) {
  return custom_helper.value(!val, this, options);
});

Handlebars.registerHelper("or", function() /* any, any, ..., options */ {
    var len = arguments.length - 1;
    var options = arguments[len];
    var val = false;
    for (var i = 0; i < len; i++) {
        if (arguments[i]) {
            val = true;
            break;
        }
    }
    return custom_helper.value(val, this, options);
});

Handlebars.registerHelper("and", function() /* any, any, ..., options */ {
    var len = arguments.length - 1;
    var options = arguments[len];
    var val = true;
    for (var i = 0; i < len; i++) {
        if (!arguments[i]) {
            val = false;
            break;
        }
    }
    return custom_helper.value(val, this, options);
});

Handlebars.registerHelper("sanitize", function(str) {
    return custom_helper.html_sanitize(str);
});

// Audit log content sanitizer (delegates to ItilUtil.sanitiseAuditLogContent).
Handlebars.registerHelper("sanitiseAuditLogContent", function(value) {
    if (value == null || value === '') {
        return new Handlebars.SafeString('');
    }
    if (typeof ItilUtil !== 'undefined' && typeof ItilUtil.sanitiseAuditLogContent === 'function') {
        return new Handlebars.SafeString(ItilUtil.sanitiseAuditLogContent(value));
    }
    var div = document.createElement('div');
    div.textContent = (typeof value === 'string') ? value : String(value);
    return new Handlebars.SafeString(div.innerHTML);
});

Handlebars.registerHelper("inflect", function(count, singular, plural, includeCount) {
    var word = count > 1 || count === 0 ? plural : singular;
    if (includeCount === true) {
        return String(count) + ' ' + word;
    } else {
        return word;
    }
});

Handlebars.registerHelper("add", function(a, b) {
    if (custom_helper.isNumber(a) && custom_helper.isNumber(b)) {
        return Number(a) + Number(b);
    }
    if (typeof a === 'string' && typeof b === 'string') {
        return a + b;
    }
    return '';
});
Handlebars.registerHelper("sub", function(len1, len2) {
  return len1-len2;
});

Handlebars.registerHelper("toInt", function(number) {
    return parseInt(number, 10);
});

Handlebars.registerHelper("JSONstringify", function(obj, indent) {
    if (!custom_helper.isNumber(indent)) {
        indent = 0;
    }
    var fn = (typeof ItilUtil !== 'undefined') ? ItilUtil.protoJSONStringify : JSON.stringify;
    return fn(obj, null, indent);
});

Handlebars.registerHelper("ellipsis", function(str, limit) {
    if (custom_helper.isString(str)) {
        if (str.length <= limit) {
            return str;
        }
        return Handlebars.helpers.truncate(str, limit) + '…';
    }
});

Handlebars.registerHelper("truncate", function(str, limit, suffix) {
    if (custom_helper.isString(str)) {
        if (typeof suffix !== 'string') {
            suffix = '';
        }
        if (str.length > limit) {
            return str.slice(0, limit - suffix.length) + suffix;
        }
        return str;
    }
});

Handlebars.registerHelper('substring', function(str, start, end) {
  return custom_helper.isString(str) ? str.substring(start, end) : '';
});

Handlebars.registerHelper("lowercase", function(str) {
    if (custom_helper.isObject(str) && str.fn) {// Have to check fn
        return str.fn(this).toLowerCase();
    }
    if (!custom_helper.isString(str)) return '';
    return str.toLowerCase();
});

Handlebars.registerHelper("occurrences", function(str, substring) {
    if (!custom_helper.isString(str)) return '';
    var len = substring.length;
    var pos = 0;
    var n = 0;
    while ((pos = str.indexOf(substring, pos)) > -1) {
        n++;
        pos += len;
    }
    return n;
});

Handlebars.registerHelper("replace", function(str, a, b) {
    if (!custom_helper.isString(str)) return '';
    if (!custom_helper.isString(a)) return str;
    if (!custom_helper.isString(b)) b = '';
    return str.split(a).join(b);
});

Handlebars.registerHelper("split", function(str, ch) {
    if (!custom_helper.isString(str)) return '';
    if (!custom_helper.isString(ch)) ch = ',';
    return str.split(ch);
});

Handlebars.registerHelper("startsWith", function(prefix, str, options) {
    var args = [].slice.call(arguments);
    options = args.pop();
    if (custom_helper.isString(str) && str.indexOf(prefix) === 0) {
        return options.fn(this);
    }
    if (typeof options.inverse === 'function') {
        return options.inverse(this);
    }
    return '';
});

Handlebars.registerHelper("titleize", function(str) {
    if (!custom_helper.isString(str)) return '';
    var title = str.replace(/[- _]+/g, ' ');
    var words = title.split(' ');
    var len = words.length;
    var res = [];
    var i = 0;
    while (len--) {
        var word = words[i++];
        res.push(custom_helper.capitalize(word));
    }
    return res.join(' ');
});

Handlebars.registerHelper("uppercase", function(str) {
    if (custom_helper.isObject(str) && str.fn) { //Have to Check
        return str.fn(this).toUpperCase();
    }
    if (!custom_helper.isString(str)) return '';
    return str.toUpperCase();
});

Handlebars.registerHelper("isEmpty", function(collection, options) {
  if (!custom_helper.isOptions(options)) {
    options = collection;
    return custom_helper.fn(true, this, options);
  }

  if (Array.isArray(collection) && !collection.length) {
    return custom_helper.fn(true, this, options);
  }

  var keys = (collection!=(null||undefined) && typeof collection === 'object')?Object.keys(collection):[];
  var isEmpty = typeof collection === 'object' && !keys.length;
  return custom_helper.value(isEmpty, this, options);
});

/**
 * Date Helper
 * -------------------------
 * @param  {String} str Date String
 * @param  {String} pattern Expected Pattern
 */
Handlebars.registerHelper("date", function (str, pattern) {
    var givenDate = new Date(str);
    pattern = (typeof pattern === 'string')?pattern:'MMMM DD, YYYY'
    if(givenDate.toString() === 'Invalid Date') givenDate = new Date();
    return moment(givenDate).format(pattern)
});

Handlebars.registerHelper("dateString", function (str, pattern) {
  var givenDate = Date.parse(str);
  pattern = (typeof pattern === 'string')? pattern :'MMMM DD, YYYY'
  if(givenDate.toString() === 'Invalid Date') givenDate = new Date();
  return givenDate.toString(pattern);
});

/* add the alias in the last*/
custom_helper.createAlias("upcase", Handlebars.helpers.uppercase);

/**
 * Date pair (date picker and time picker)
 * -------------------------
 * @param  {String} custom_class for date_time_box wrapper
 * @param  {String} disable_date to disable datepicker
 * @param  {String} disable_time to disable timepicker
 */
Handlebars.registerHelper('datepair', function(options) {
  var custom_class = options.hash['custom_class'] || '',
      disable_date = options.hash['disable_date'] ? 'disabled' : '',
      disable_time = options.hash['disable_time'] ? 'disabled' : '',
      exclude_time = options.hash['exclude_time'] ? true : false,
      required = options.hash['required'] ? 'required' : '',

      output = '<div class="pos-rel '+custom_class+'"><div class="date_time_box">'+
      '<input class="datepair '+required+' date '+disable_date+'" placeholder="'+getDateFormat("datetime_placeholder")+'" type="text" aria-required="true" readonly="readonly" '+disable_date + appendID('date') +'>';
      if(!exclude_time) {
          output += '<input class="datepair '+required+' time ui-timepicker-input '+disable_time+'" placeholder="HH:MM" type="text" aria-required="true" autocomplete="off" '+disable_time + appendID('time') +'>';
      }
      output += '</div></div>';
      function appendID(str){
        if(options.hash['id'])
          return ' id="' + options.hash['id'] + '_' + str + '"';
        return '';
      }

      return new Handlebars.SafeString(output);
});

Handlebars.registerHelper("generateUniqueId", function(chars) {
  var chars = chars || 5;
  var primary = '';
  var secondary = '';

  var text = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
  var special = "!@$%&*_";

  for (var i = 0; i < chars; i++){
    primary += text.charAt(Math.floor(Math.random() * text.length));
    secondary += text.charAt(Math.floor(Math.random() * text.length));
  }

  return primary+special.charAt(Math.floor(Math.random() * special.length))+secondary;
});

// Includes string
Handlebars.registerHelper('inArray', function(array, value, options) {
  if(array != undefined && array.indexOf(value) > -1) {
    return options.fn(this);
  }
  return options.inverse(this);
});

// Check for object type
Handlebars.registerHelper('isObject', function(value) {
  return value != null && typeof value == "object";
});

// Check for number type
Handlebars.registerHelper('isNumber', function(value) {
  return value !== null && typeof value === "number";
});

Handlebars.registerHelper("toSentence", function(){
    var array = [].slice.call(arguments,0,-1)[0];
    var wordsConnector = ", ",
        twoWordsConnector = " and ",
        lastWordConnector = ", and ",
        sentence;
    switch(array.length) {
        case 0:
            sentence = "";
            break;
        case 1:
            sentence = array[0];
            break;
        case 2:
            sentence = array[0] + twoWordsConnector + array[1];
            break;
        default:
            sentence = array.slice(0, -1).join(wordsConnector) + lastWordConnector + array[array.length - 1];
            break;
    }
    return sentence;
});

Handlebars.registerHelper("toSentenceFromEmails", function(){
  var array = [].slice.call(arguments,0,-1)[0];
  var wordsConnector = ", ",
      twoWordsConnector = " and ",
      lastWordConnector = ", and ",
      sentence;
  switch(array.length) {
      case 0:
          sentence = "";
          break;
      case 1:
          sentence = array[0].email;
          break;
      case 2:
          sentence = array[0].email + twoWordsConnector + array[1].email;
          break;
      default:
          sentence = array.slice(0, -1).map(function(val){return val.email}).join(wordsConnector) + lastWordConnector + array[array.length - 1].email;
          break;
  }
  return sentence;
});

Handlebars.registerHelper('eobImg',function(){
    var name = arguments[0];
    return jQuery('<img>',{src:"/assets/itil/eob/"+name+".svg",alt:name}).wrap('<p></p>').parent().html();

});

Handlebars.registerHelper('escapeExpression',function(text){
    return Handlebars.escapeExpression(text);
});

Handlebars.registerHelper('arrayFromCount',function(count){
  var dummyArray = [];
  for(i=0; i< count; i++) {
    dummyArray.push(i);
  }

  return dummyArray;
});

Handlebars.registerHelper('profileImageUrl', function(actor_id) { 
  return API_V2_PATH+'/users/'+actor_id+'/profile_image_no_blank?hashval='+fsCryptoJS.MD5("actor_id:"+actor_id);
});

Handlebars.registerHelper('renderPageHeaderTitle', function(){
  var options = arguments[0];
  jQuery('#header-page-title-container').html(options.fn(options.data.root));

  return;
});

Handlebars.registerHelper('increment', function (index) {
	return ++index;
});

Handlebars.registerHelper('checkLength', function (options, key) {
  return !!options[key].length;
});

Handlebars.registerHelper('slice', function(string, start, end){
  return string.slice(start, end);
});

Handlebars.registerHelper('includes', function(array, value){
  return array.includes(value);
});

/**
 * Helper to render a template repeatedly
 * --------------------
 * @param {Number} count
 * 
 * @usage
 *    {{#repeat count}}
 *    ...
 *    {{/repeat}}
 */
Handlebars.registerHelper('repeat', function(count, options) {
  var accumulated = '';
  for(var i = 1; i <= count; i++)
    accumulated += options.fn(i);
  return accumulated;
});

// Use this helper to generate unique id since generateUniqueId is unreliable
Handlebars.registerHelper('uuid', function() {
  return uuid();
});

/**
 * Test a value for truthiness and add an attribute to a HTML element if the value is truthy
 *
 * @param {*} test value to test for truthiness
 * @param {string} attribute name of the attribute to be added
 * @param {string} value value to assign to the attribute
 */
Handlebars.registerHelper('conditional_attribute', function(test, attribute, value) {
  if (!test) return '';

  return new Handlebars.SafeString(attribute + '="' + value + '"');
});

Handlebars.registerHelper('wsIcon', function(icon) {
  return window.WS_SVG_ICONS && window.WS_SVG_ICONS[icon];
});

Handlebars.registerHelper('timeDuration', function(startTime, endTime) {
  const start = moment(startTime, 'HH:mm a');
  const end = moment(endTime, 'HH:mm a');
  
  const duration = moment.duration(end.diff(start));
  const hours = parseInt(duration.asHours());
  const minutes = parseInt(duration.asMinutes()) % 60;
  
  // return [hours, minutes];
  return `(${hours} ${I18n.t('js_translations.ola_policy.hours')}${minutes ? ` ${minutes} ${I18n.t('js_translations.ola_policy.minutes')}` : ''})`
});

Handlebars.registerHelper('get', function(obj, key) {
  return obj && obj[key];
});

var TOTAL_COLORS = 5;
Handlebars.registerHelper('workspace_logo', function (workspace, blankLogoPath) {
	var CHECK_FOR_ALPHABETS = /[a-z]/i;
	var wrapperClass = workspace.wrapper_class || '';
	var showName = workspace.show_name;
  // for contact groups its logo_url in api
	var logoUrl = workspace.workspace_logo || workspace.logo_url;
	var logoIcon = workspace.preferences && workspace.preferences.logo_icon;
	var logoIconSvg = logoIcon && Handlebars.helpers.wsIcon(logoIcon);
	var logoClass = workspace.logo_class || 'small-drop';
	var marginClass = showName ? '' : 'mr5';
	var logoIconEle;

	if(logoUrl) {
		logoIconEle = jQuery('<img/>').attr({
			src: logoUrl,
			alt: workspace.name,
			class: logoClass + ' ' + marginClass,
			loading: 'lazy',
			onerror: "imgerror(this)"
		});
	}
	else if (logoIconSvg) {
		logoIconEle = jQuery(logoIconSvg).addClass(logoClass + ' ' + marginClass);
	}
	else {
		var code = (hash_code(workspace.name) % TOTAL_COLORS) + 1;
		var initials = workspace.name.trim();
		var letters = initials.split(' ').filter(function(elem) {
			return !!elem;
		});

		if (letters.length > 1) {
			var first = custom_helper.capitalize(letters.shift()[0]);
			var last = custom_helper.capitalize(letters.shift()[0]);
			initials = first + last;
		} else {
			initials = custom_helper.capitalize(letters.shift()[0]);
		}

		if (CHECK_FOR_ALPHABETS.test(initials)) {
			logoIconEle = jQuery('<div/>').attr({
				class: 'ws-logo ws-icon client--bg--' + code + ' ' + logoClass + ' ' + marginClass
			}).append(jQuery('<div/>').attr({
				class: 'logo-name'
			}).append(initials));
		}
		else {
			logoIconEle = jQuery('<img/>').attr({
				src: blankLogoPath,
				class: logoClass + ' ' + marginClass,
				loading: 'lazy',
				onerror: "imgerror(this)"
			});
		}
	}

	var wrapperDiv = jQuery('<div/>').attr({
		class: 'ws-logo-name-wrapper ' + wrapperClass
	});
	wrapperDiv.append(logoIconEle);

	if (showName) {
		wrapperDiv.append(jQuery('<div/>').attr({
			class: 'ws-name ellipsis'
		}).text(workspace.name));
	}

	return new Handlebars.SafeString(wrapperDiv.prop('outerHTML'));
});

Handlebars.registerHelper('placeholderFieldIcon', function(key) {
  var placeholderFieldTypeIconMap = {
    "text": "text-icon",
    "dropdown": "dropdown-icon",
    "lookup": "dropdown-icon",
    "date_time": "date-icon",
    "checkbox": "checkbox-icon",
    "paragraph": "paragraph-icon",
    "number": "number-icon",
    "decimal": "decimal-icon",
  };
  return placeholderFieldTypeIconMap[key];
});

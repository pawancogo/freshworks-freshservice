var froalaPendingUploads = 0;
var froalaUtilMethods = {
  validateFroalaDragAndDropFiles: function(textEditor) {
    textEditor.events.on('drop', function (ev) {
      var draggedFiles = ev.originalEvent.dataTransfer.items;
      var dragAllowedTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/bmp', 'image/jpg', 'image/webp'];
      for (var i = 0; i < draggedFiles.length; i++) {
        var isImgDragged = dragAllowedTypes.includes(draggedFiles[i].type);
        if (!isImgDragged) { //file which isn't image
          ev.stopPropagation();
          ev.preventDefault();
          new FSToastr({
            message: I18n.t('portal.common.error_inline_type'),
            type: 'error'
          }, true);
          return false;
        }
      }
    }, true);
  },
  addAriaToFroalaListDropdowns: function(textareaEditor) {
    // Add aria-labels to list dropdown buttons in the toolbar (dropdowns are in textareaEditor.$box container)
    var orderedListDropdown = textareaEditor.$box.find('[id^="formatOLOptions"]');
    var unorderedListDropdown = textareaEditor.$box.find('[id^="formatULOptions"]');
    orderedListDropdown.attr('aria-label', I18n.t('portal.froala.ordered_list_dropdown'));
    unorderedListDropdown.attr('aria-label', I18n.t('portal.froala.unordered_list_dropdown'));
  }
};

var FROALA_OPTIONS = {
  key: SEC_KEYS.froala,

  placeholderText: '',

  toolbarButtons: [
    'bold', 'italic', 'underline',
    'formatOL', 'formatUL',
    'textColor', 'backgroundColor',
    'outdent', 'indent', 'insertLink',
    'insertImage', 'clearFormatting'
  ],

  quickInsertEnabled: false,

  pasteDeniedAttrs: ['class', 'id'],

  pasteDeniedStyleProps: [
    'background', 'background-color', 'margin-top', 'margin-right', 'word-spacing',
    'float', 'outline', 'font-style', 'vertical-align', 'text-rendering', 'font-variant',
    'letter-spacing', 'orphans', 'text-transform', 'white-space', 'widows',
    '-webkit-text-stroke-width', 'display', 'position', 'overflow', 'text-overflow',
    'text-decoration', 'font-variant-ligatures', 'font-variant-caps'
  ],

  pasteAllowedStyleProps: ['.*'],

	pasteDeniedTags: ['meta'], // By default, it is ["colgroup", "col", "meta"]. In order to get proper table layout when copied from Excel, removing the "colgroup" and "col" tags from it.

	wordPasteTableFullWidth: false, // To avoid full width to table when pasting from Excel

  wordPasteModal: false, // To skip showing keep formatting popup while pasting from word and keeps formatting by default.

  richText: true,

  attribution: false,
  
  videoUpload: false,

  imageUploadURL: '/api/_/inline_images',
  imageAllowedTypes: ["jpeg", "jpg", "png", "gif", "webp", 'bmp'],

  imageDefaultWidth: 'auto',

  imageInsertButtons: ['imageUpload', 'imageByURL'],

  requestWithCredentials: true,

  requestHeaders: {
    'X-CSRF-Token': document.querySelector('meta[name="csrf-token"]').getAttribute('content')
  },

  imageDefaultAlign: 'left',

  imageUploadRemoteUrls: false,

  focusOnMarker: true,

  pasteDeniedStyleProps: [
    'background', 'background-color', 'margin-top', 'margin-right', 'word-spacing',
    'float', 'outline', 'font-style', 'vertical-align', 'text-rendering', 'font-variant',
    'letter-spacing', 'orphans', 'text-transform', 'white-space', 'widows',
    '-webkit-text-stroke-width', 'display', 'position', 'overflow', 'text-overflow',
    'text-decoration', 'font-variant-ligatures', 'font-variant-caps'
  ],

  height: 157,

  charCounterCount: false,

  htmlRemoveTags: ['script', 'style', 'base'],

  htmlAllowedTags: [
    'a', 'abbr', 'address', 'area', 'article', 'aside', 'audio',
    'b', 'base', 'bdi', 'bdo', 'blockquote', 'br', 'button',
    'canvas', 'caption', 'cite', 'code', 'col', 'colgroup',
    'datalist', 'dd', 'del', 'details', 'dfn', 'dialog', 'div', 'dl', 'dt',
    'em', 'embed',
    'font', 'fieldset', 'figcaption', 'figure', 'footer', 'form',
    'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'header', 'hgroup', 'hr',
    'i', 'iframe', 'img', 'input', 'ins',
    'kbd', 'keygen',
    'label', 'legend', 'li', 'link',
    'main', 'map', 'mark', 'menu', 'menuitem', 'meter',
    'nav', 'noscript',
    'object', 'ol', 'optgroup', 'option', 'output',
    'p', 'param', 'pre', 'progress',
    'queue',
    'rp', 'rt', 'ruby',
    's', 'samp', 'script', 'style', 'section', 'select', 'small', 'source', 'span', 'strike', 'strong', 'sub', 'summary', 'sup',
    'table', 'tbody', 'td', 'textarea', 'tfoot', 'th', 'thead', 'time', 'title', 'tr', 'track',
    'u', 'ul',
    'var', 'video',
    'wbr'
  ],

  htmlAllowedAttrs: [
    'accept', 'accept-charset', 'accesskey', 'action', 'align', 'allowfullscreen',
    'allowtransparency', 'alt', 'async', 'autocomplete', 'autofocus', 'autoplay', 'autosave',
    'background', 'bgcolor', 'border',
    'charset', 'cellpadding', 'cellspacing', 'checked', 'cite', 'class', 'color', 'cols',
    'colspan', 'content', 'contenteditable', 'contextmenu', 'controls', 'coords',
    'data-.*', 'datetime', 'default', 'defer', 'dir', 'dirname', 'disabled', 'download', 'draggable', 'dropzone',
    'enctype',
    'for', 'form', 'formaction', 'frameborder',
    'headers', 'height', 'hidden', 'high', 'href', 'hreflang', 'http-equiv',
    'icon', 'id', 'ismap', 'itemprop',
    'keytype', 'kind', 'label',
    'lang', 'language', 'list', 'loop', 'low',
    'max', 'maxlength', 'media', 'method', 'min', 'mozallowfullscreen', 'multiple', 'muted',
    'name', 'novalidate',
    'open', 'optimum',
    'pattern', 'ping', 'placeholder', 'playsinline', 'poster', 'preload', 'pubdate',
    'radiogroup', 'readonly', 'rel', 'required', 'reversed', 'rows', 'rowspan',
    'sandbox', 'scope', 'scoped', 'scrolling', 'seamless', 'selected', 'shape', 'size', 'sizes', 'span',
    'src', 'srcdoc', 'srclang', 'srcset', 'start', 'step', 'summary', 'spellcheck', 'style',
    'tabindex', 'target', 'title', 'type', 'translate',
    'usemap',
    'value', 'valign',
    'webkitallowfullscreen', 'width', 'wrap'
  ],

  direction: document.documentElement.getAttribute("dir") || 'auto',

  events: {
    focus: function() {
      this.$box.addClass('focus-color');
      this.$box.find('.fr-second-toolbar').addClass('show');
    },
    
    blur: function() {
      this.$box.removeClass('focus-color');
      this.$box.find('.fr-second-toolbar').removeClass('show');
    },

    'contentChanged': function () {
      // NOTE: This to match the validation events in jQuery Validate to the original textarea element
      this.$oel && $(this.$oel[0]).trigger('keyup');
    },

    'initialized': function () {
      froalaUtilMethods.validateFroalaDragAndDropFiles(this);
      froalaUtilMethods.addAriaToFroalaListDropdowns(this);
    },

    'image.beforeUpload': function(img) {
      froalaPendingUploads++;
      triggerFroalaImageEvent("imageBeforeUpload", { detail: { img: img, froalaPendingUploads: froalaPendingUploads}});
    },

    'image.error': function(img) {
      froalaPendingUploads--;
      triggerFroalaImageEvent("imageUploaderror", { detail: { img: img, froalaPendingUploads: froalaPendingUploads}});
    },

    'image.inserted': function (img) {
      froalaPendingUploads--;
      triggerFroalaImageEvent("imageInserted", { detail: { img: img, froalaPendingUploads: froalaPendingUploads}});
      img[0].setAttribute('data-id', img[0].getAttribute('fileid'));
    },

    'image.uploaded': function(response) {
      console.log(response);
      var form = jQuery(this.el).parents('form');
      if(form.length && form.find('input[name="redactor_image_field"]').length) {
        var input = form.find('input[name="redactor_image_field"]')[0];
        var val = JSON.parse(input.value);
        val.push(JSON.parse(response).fileid);
        input.value = JSON.stringify(val);
      }

      // var input = document.getElementsByClassName('')
    }
  }
};

function triggerFroalaImageEvent(eventName, eventData) {
  const event = new CustomEvent(eventName, eventData);
  document.dispatchEvent(event); // Dispatch the custom event
}

// Extended Froala options with custom field editor toolbar
function constructCustomFieldEditorFroalaOptions(buttonsVisible = 12, editable = true) {
  return Object.assign({}, FROALA_OPTIONS, {
    toolbarButtons: {
      moreMisc: {
        buttons: [
          'bold', 'strikeThrough', 'italic', 'underline', '|',
          'formatOL', 'formatUL', '|', 'insertLink', 'insertImage', '|', 'paragraphFormat', 'fontFamily', 'textColor', 'backgroundColor', '|', 'fontSize', 'align', 'indent', 'outdent', 'insertTable', 'insertHR', 'clearFormatting'
        ],
        align: 'left',
        buttonsVisible: buttonsVisible
      }
    },
    toolbarSticky: false,
    events: Object.assign({}, FROALA_OPTIONS.events, {
      'table.inserted': function(table) {
        table.style.borderCollapse = 'collapse';
        table.style.border = '1px solid #eaeef2';
        jQuery(table).find('th, td').each(function() {
          this.style.border = '1px solid #eaeef2';
          this.style.padding = '8px';
        });
      },
      'initialized': function () {
        if (!editable) {
          this.edit.off();
        }
        froalaUtilMethods.validateFroalaDragAndDropFiles(this);
        froalaUtilMethods.addAriaToFroalaListDropdowns(this);
      }
    })
  });
}
if(!PORTAL.logged_in)
  FROALA_OPTIONS.toolbarButtons.splice(-2, 1);

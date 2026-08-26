const FROALA_EDITOR_MIN_WIDTH = 460
const FROALA_EDITOR_DEFAULT_WIDTH = 668 
const FROALA_EDITOR_WIDTH = {
  min: 460,
  defaultWidthMax: 668,
  defaultWidthMin: 366,
  defaultTopSpacing: 50
}

function PortalDesginerFroala(targetElem) {
  this.targetElemProperty = {
    ceId: targetElem.getAttribute('data-ce-id'),
    draggable: targetElem.dataset && targetElem.dataset.ceDraggable === "true",
    top: targetElem.getBoundingClientRect().top,
    left: targetElem.parentElement.offsetLeft,
    width: targetElem.parentElement.offsetWidth
  };
  this.destoryCurrentEditor();
  this.init(targetElem);
}

PortalDesginerFroala.prototype  = {
  init: function(targetElem){

    var editor = document.createElement('custom-editor');

    editor.setAttribute('data-target-ceid', this.targetElemProperty.ceId);
    editor.innerHTML = targetElem.innerHTML;

    var elemStlyes = getLimitedStyles(targetElem, this.constants.ESSENTIAL_STYLES);

    editor.style.top = this.editorDimensionTop() + 'px';
    editor.style.left = this.targetElemProperty.left + 'px';

    var textWidget;
    textWidget = this.targetElemProperty.draggable ? this.buildTextWidget(editor) : editor;

    document.body.appendChild(textWidget);

    targetElem.style.visibility = 'hidden';

    this.initiatePlaceholderOptions();

    var options = this.getFrOptions(targetElem, elemStlyes);
    
    window.currentEditor = new FroalaEditor(editor, options);

    if(!$("[data-ce=true].transparent-overlay").length){
        var overlayElem = document.createElement('div');
        overlayElem.className="transparent-overlay";
        overlayElem.dataset['ce']=true;
        overlayElem.addEventListener('click', this.onClickOutside);
        $(targetElem).closest('section')[0].append(overlayElem)
    }

    $('.transparent-overlay').css('display', 'block');
    
    $(document).on('mouseup keydown', 'custom-editor .fr-element[contenteditable="true"]', this.onTextEdit );
  },
  destoryCurrentEditor: function(){
    if(!document.getElementsByTagName('custom-editor').length) return;
    $(document).off('mouseup keyup', 'custom-editor .fr-element[contenteditable="true"]');
    var ceId = document.getElementsByTagName('custom-editor')[0].getAttribute('data-target-ceid');
    
    currentEditor.destroy();
    document.getElementsByTagName('custom-editor')[0].remove();
    delete window.designerFroalaInstance;
    
    var targetElement = document.querySelector('[data-ce-id="' + ceId + '"]');
    targetElement.style.visibility = null;
    targetElement.addEventListener('click', onEdit)
    
    var translationData = getEditorTranslationData(targetElement);
    
    var ceData={
      id: ceId,
      type: $(targetElement).data('ce-type'),
      translationPath: $(targetElement).data('ce-translation'),
      placeholders: translationData.placeholders
    }

    sendToEditor({
        action: 'update',
        ceData,
        translation: translationData.translationHTML,
        translationText: translationData.translationText
    })
    if(this.targetElemProperty.draggable){
      document.getElementsByClassName('active-text-widget')[0].remove();
    }
  },
  initiatePlaceholderOptions: function(){
    FroalaEditor.DefineIcon('placeholder_dropdown', {
      NAME: I18n.t('portal.builder.insert_placeholder_name'),
      template : 'text'
    });
    
    FroalaEditor.RegisterCommand('placeholder_dropdown', {
      title: I18n.t('portal.builder.placeholder_cmd_title'),
      focus: false,
      undo: false,
      refreshAfterCallback: true,
      callback: function () {
        sendToEditor({
          action: "togglePlaceholder",
          ceData:{}
        })
      }
    });
  },
  getFrOptions: function(targetElem, elemStlyes){
    var options = Object.assign({}, FROALA_OPTIONS);

    options.toolbarButtons = this.constants.TOOLBAR_BUTTONS;
    options.htmlRemoveTags = this.constants.REMOVE_TAGS;
    options.autofocus= true;
    options.htmlAllowedTags = this.constants.ALLOWED_TAGS;
    options.htmlAllowedAttrs = this.constants.ALLOWED_ATTRIBUTES;
    options.events = Object.assign(options.events, {
      contentChanged: this.updateLiveContent,
      "commands.before": this.onCommandsBefore,
      initialized: function() {
        this.el.setAttribute('style', elemStlyes);
        this.el.nextElementSibling && this.el.nextElementSibling.className==='fr-placeholder' && this.el.nextElementSibling.setAttribute('style', elemStlyes+";color:#AAA");
        this.el.setAttribute('data-outline-text', I18n.t('portal.builder.outline_text'));
        this.selection.setAtEnd(this.$el.get(0));
        this.selection.restore();
      },
    })
    if(this.targetElemProperty.draggable){
      options.width = this.targetElemProperty.width
    }else{
      options.width = targetElem.offsetWidth < FROALA_EDITOR_MIN_WIDTH ? FROALA_EDITOR_MIN_WIDTH : targetElem.offsetWidth;
    }
    options.height = null;
    options.heightMin = targetElem.offsetHeight + $(targetElem).css('padding-top') +  $(targetElem).css('padding-bottom');
    options.enter = FroalaEditor.ENTER_BR;
    options.linkEditButtons = this.constants.LINK_EDIT_BUTTONS;
    options.linkAutoPrefix = this.constants.LINK_AUTO_PREFIX;
    options.linkInsertButtons = this.constants.LINK_INSERT_BUTTONS;
    options.pastePlain = this.constants.PASTE_PLAIN;
    options.placeholderText = I18n.t("portal.builder.enter_your_text");
    options.fontSize = Array(72).fill().map((_, i) => i+1);
    if(this.constants.RTL_LANGUAGES.includes(I18n.currentLocale())) options.direction = 'rtl';
    return options;
  },
  onCommandsBefore: function(cmd, param){
    if(cmd==='fontSize'){
      let computedSize = Number(param.slice(0,-2))/16; //Slicing last 2 chars as param will contain value in px (say 14px) //By default 1 rem = 16px 
      this.fontSize.apply(`clamp(14px, ${computedSize}rem, 4.5rem)`); //min-value->14px, max-value -> 72/16 (max-fontsize allowed in froala editor/1rem)
      return false;
    }
  },
  updateLiveContent: function(){
    var ceId = document.getElementsByTagName('custom-editor')[0].getAttribute('data-target-ceid');
    
    var targetElement = document.querySelector('[data-ce-id="' + ceId + '"]');
    targetElement.innerHTML = this.html.get();
    targetElement.style.visibility = 'hidden';
      
    var translationData = getEditorTranslationData(targetElement);
    
    var ceData={
      id:ceId,
      type: $(targetElement).data('ce-type'),
      translationPath: $(targetElement).data('ce-translation'),
      placeholders: translationData.placeholders
    }

    sendToEditor({
      action: 'update',
      ceData,
      translation: translationData.translationHTML,
      translationText: translationData.translationText,
      isLiveUpdate: true
    })
    var editorElem = document.getElementsByTagName('custom-editor')[0].querySelector('.fr-element');
    $(editorElem).focus();
  },
  onClickOutside: function(event){
    if(document.getElementsByTagName('custom-editor').length && !document.getElementsByTagName('custom-editor')[0].contains(event.target)) {
      $('.transparent-overlay').css('display', 'none');
      window.designerFroalaInstance.destoryCurrentEditor();
      $(event.currentTarget).closest('section')[0].click();
      event.stopImmediatePropagation();
    }
  },
  insertPlaceholder: function(key){
    var placeholder=key.slice(2,-2) //?removing the curly braces Ex:{{user_info.name}} => user_info.name
    var placeholderVal = this.getPlaceholderValue(placeholder)
    return '<span class="placeholder-text" data-ce-intl-placeholder="' + placeholder + '">' + placeholderVal + '</span>';
  },
  getPlaceholderValue: function(placeholder){
    if(!placeholder) return '';
    var pathArr = placeholder.split('.');
    var placeholderValue = this.findValueFromPath(pathArr, GLOBAL_CONTEXT_FOR_TEMPLATES);
    if(placeholderValue) return placeholderValue
    return `%{${placeholder}}`;
  },
  findValueFromPath: function(path, obj){
    return path.reduce(function(prev, curr){
      if(!prev || !prev[curr]) return '';
      return prev[curr];
    },obj)
  },
  onPlaceholderEdit: function(event){
    document.querySelector('custom-editor [data-cmd="clearFormatting"]').classList.add('fr-disabled');

    document.querySelector('[data-cmd="placeholder_dropdown"]').classList.add('fr-disabled');

    event.preventDefault();
  },
  onTextEdit: function(event){
    function isPlaceholderElement(node){
      return node.parentElement && node.parentElement.closest('.placeholder-text[data-ce-intl-placeholder]');
    }
    function isExtraSpaceNeeded(siblingNode, isPrevious){
      if(!siblingNode) return true;

      //* Sibling is not text node
      if(siblingNode.nodeType!==Node.TEXT_NODE) 
        return siblingNode.innerHTML!=="&nbsp;";
      
      //* Sibling is a text node
      var spaceIndex = isPrevious && siblingNode.wholeText.length-1 || 0;
      return siblingNode.wholeText[spaceIndex]!==" ";
      
    }
    var oldSelectionNode = window.getSelection().anchorNode;
    setTimeout(function(){
      var selection = window.getSelection();
      var anchorNode = selection.anchorNode; //? Node at selection start
      var focusNode = selection.focusNode; //? Node at selection end
      var anchorOffset = selection.anchorOffset;
      var focusOffset = selection.focusOffset;
      var backward = false;
      var position = anchorNode.compareDocumentPosition(focusNode);
      var selectionContainsPlaceholder = false;
      var RIGHT_ARROW_KEY = 39;
      

      if(isPlaceholderElement(anchorNode)){
        var anchorPlacholderNode =  anchorNode.parentElement.closest(".placeholder-text[data-ce-intl-placeholder]")
        var anchorPreviousSibling = anchorPlacholderNode.previousSibling;
        if(isExtraSpaceNeeded(anchorPreviousSibling, true)){
          anchorPlacholderNode.insertAdjacentHTML('beforebegin', `<span class="extra-space">&nbsp;</span>`);
        }
      }
      if(isPlaceholderElement(focusNode)){
        var focusPlacholderNode =  focusNode.parentElement.closest(".placeholder-text[data-ce-intl-placeholder]")
        var focusNextSibling = focusPlacholderNode.nextSibling;
        if(isExtraSpaceNeeded(focusNextSibling)){
          focusPlacholderNode.insertAdjacentHTML('afterend', `<span class="extra-space">&nbsp;</span>`);
        }
      }
      if(event.keyCode===RIGHT_ARROW_KEY && selection.isCollapsed && isPlaceholderElement(oldSelectionNode)){
        var placeholderNode = oldSelectionNode.parentElement.closest(".placeholder-text[data-ce-intl-placeholder]");
        var rangeobj = document.createRange();
        var nextSibling = placeholderNode.nextSibling
        rangeobj.setStart(nextSibling, 1)
        rangeobj.setEnd(nextSibling, 1);

        rangeobj.collapse(true);
        selection.removeAllRanges();
        selection.addRange(rangeobj);
        return;
      }

      if (!position && anchorOffset > focusOffset || position === Node.DOCUMENT_POSITION_PRECEDING){
        backward = true;
      }
      
      if(!backward && isPlaceholderElement(anchorNode)){
        anchorOffset = 0;
        selectionContainsPlaceholder = true;
      }

      if(!backward && isPlaceholderElement(focusNode)){
        focusOffset = focusNode.length;
        selectionContainsPlaceholder = true;
      }

      if(backward && isPlaceholderElement(anchorNode)){
        anchorOffset = anchorNode.length;
        selectionContainsPlaceholder = true;
      }

      if(backward && isPlaceholderElement(focusNode)){
        focusOffset = 0;
        selectionContainsPlaceholder = true;
      }
      
      selection.setBaseAndExtent(anchorNode, anchorOffset, focusNode, focusOffset);

      var placeholderNodes = document.querySelector('custom-editor .fr-element').querySelectorAll('.placeholder-text[data-ce-intl-placeholder]');

      if(!selectionContainsPlaceholder){

        for(node of placeholderNodes){
          if(selection.containsNode(node, true)){
            selectionContainsPlaceholder = true;
            break;
          }
        }

      }

      if(!selectionContainsPlaceholder){
        document.querySelector('custom-editor [data-cmd="clearFormatting"]').classList.remove('fr-disabled');
      }
      else{
        document.querySelector('custom-editor [data-cmd="clearFormatting"]').classList.add('fr-disabled');
      }

    }, 0)

  },
  constants:{
    ESSENTIAL_STYLES: ['color', 'font-size', 'font-weight', 'font-family', 'background-color', 'text-align'],
    TOOLBAR_BUTTONS: [
      'bold', 'italic', 'underline', 'fontSize', 'textColor', 'backgroundColor','alignLeft', 'alignCenter', 'alignRight', 'alignJustify', 'insertLink', 'clearFormatting','placeholder_dropdown'
    ],
    REMOVE_TAGS: ['script', 'style', 'base'],
    ALLOWED_TAGS: [
      'a', 'abbr', 'address', 'area', 'article', 'aside', 'audio',
      'b', 'base', 'bdi', 'bdo', 'blockquote', 'br', 'button',
      'canvas', 'caption', 'cite', 'code', 'col', 'colgroup',
      'datalist', 'dd', 'del', 'details', 'dfn', 'dialog', 'div', 'dl', 'dt',
      'em', 'embed',
      'font', 'fieldset', 'figcaption', 'figure', 'footer', 'form',
      'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'header', 'hgroup', 'hr',
      'i', 'input', 'ins',
      'kbd', 'keygen',
      'label', 'legend', 'li', 'link',
      'main', 'map', 'mark', 'menu', 'menuitem', 'meter',
      'nav', 'noscript',
      'object', 'ol', 'optgroup', 'option', 'output',
      'p', 'param', 'pre', 'progress',
      'queue',
      'rp', 'rt', 'ruby',
      's', 'samp', 'style', 'section', 'select', 'small', 'source', 'span', 'strike', 'strong', 'sub', 'summary', 'sup',
      'table', 'tbody', 'td', 'textarea', 'tfoot', 'th', 'thead', 'time', 'title', 'tr', 'track',
      'u', 'ul',
      'var', 'video',
      'wbr'
    ],
    ALLOWED_ATTRIBUTES: [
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
      'webkitallowfullscreen', 'width', 'wrap',
      'code-brush'
    ],
    LINK_EDIT_BUTTONS:['linkOpen', 'linkEdit'],
    LINK_AUTO_PREFIX: 'https://',
    LINK_INSERT_BUTTONS: ['linkBack'],
    RTL_LANGUAGES: ['ar', 'he'],
    PASTE_PLAIN: true
  },
  buildTextWidget: function(editor){
    var textWidget;
    textWidget = document.createElement('div');
    textWidget.className="active-text-widget";

    var deleteIcon = $(BUILDER_TEMPLATES['widgets/delete_widget']())[0];
    deleteIcon.addEventListener('click', this.onClickTextWidgetDelete.bind(this));

    deleteIcon.style.top = editor.style.top;
    deleteIcon.style.left =  this.targetElemProperty.left + this.targetElemProperty.width + 'px';

    textWidget.append(editor);
    textWidget.append(deleteIcon);

    return textWidget;
  },
  editorDimensionTop: function(){
    if(this.targetElemProperty.draggable){
      //Based on the targetElem default width need to reduce the topSpacing to fix the alignment issue
      return this.targetElemProperty.top + document.documentElement.scrollTop - this.getEditorTopSpacing();
    }
    else {
      return (this.targetElemProperty.top >= 60) ? this.targetElemProperty.top - 70 : this.targetElemProperty.top;
    }
  },
  onClickTextWidgetDelete: function() {
    $('.transparent-overlay').css('display', 'none');
    this.destoryCurrentEditor();
    deleteWidget($('[data-ce-id='+ this.targetElemProperty.ceId +']')[0]);
  },
  getEditorTopSpacing: function(){
    let row = this.targetElemProperty.width < FROALA_EDITOR_WIDTH.defaultWidthMin ? 3 : (this.targetElemProperty.width < FROALA_EDITOR_WIDTH.defaultWidthMax ? 2 : 1)
    return FROALA_EDITOR_WIDTH.defaultTopSpacing * row;
  }
}
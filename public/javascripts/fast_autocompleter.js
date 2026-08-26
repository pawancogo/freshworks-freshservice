if (typeof(Autocompleter) == 'undefined') { Autocompleter = {}; }

Autocompleter.Json = ProtoClass.create(Autocompleter.Base, {
  initialize: function(element, update, lookupFunction, options) {
    options = options || {};
    this.baseInitialize(element, update, options);
    this.lookupFunction = lookupFunction;
    this.options.choices = options.choices || 10;
  },
  
  getUpdatedChoices: function() {
    this.lookupFunction(this.getToken().toLowerCase(), this.updateJsonChoices.bind(this));
  },
  
  updateJsonChoices: function(choices) {
    this.updateChoices('<ul>' + choices.slice(0, this.options.choices).map(this.jsonChoiceToListChoice.bind(this)).join('') + '</ul>');
  },
  
  jsonChoiceToListChoice: function(choice, mark) { 
    return '<li>' + choice.fs_escapeHTML() + '</li>';
  }
});

// Schedules the next request
// Only remembers two at a time. The current request, and the waiting request
//
//     rateLimiter = new Autocompleter.RateLimiting();
//     rateLimiter.sendRequest(r1, callback); // sends the first request
//     rateLimiter.sendRequest(r2, callback); // schedules the second request
//
//     // if r1 has not returned
//     //   schedule r3, throw away r2
//     // if r1 has returned
//     //   r2 is the current request, r3 is still scheduled
//     rateLimiter.sendRequest(r3, callback); // if r1 has not returned
//
Autocompleter.RateLimiting = function() {
  this.currentRequest = null;
  this.scheduledRequest = null;
};

Autocompleter.RateLimiting.prototype = {

  schedule: function(f, searchTerm, callback) {
    this.scheduledRequest = { f:f, searchTerm:searchTerm, callback:callback };
    this._sendRequest();
  },

  _sendRequest: function() {
    if (!this.currentRequest) {
      this.currentRequest = this.scheduledRequest;
      this.scheduledRequest = null;

      this.currentRequest.f(this.currentRequest.searchTerm, this._callback.bind(this));
    }
  },

  _callback: function(data) {
    this.currentRequest.callback(data);
    this.currentRequest = null;
    if (this.scheduledRequest) {
      this._sendRequest();
    }
  }

};

Autocompleter.Cache = ProtoClass.create({
  initialize: function(backendLookup, options) {
    this.cache = new Hash();
    this.backendLookup = backendLookup;
    this.rateLimiter = new Autocompleter.RateLimiting();
    this.options = Object.fs_extend({
      choices: 10,
      fuzzySearch: false,
      searchKey: "searchKey"
    }, options || {});
  },
  
  lookup: function(term, callback) {
    return this._lookupInCache(term, null, callback) ||
      this.rateLimiter.schedule(this.backendLookup, term,
        this._storeInCache.fs_curry(term, callback).bind(this));
  },
  
  _lookupInCache: function(fullTerm, partialTerm, callback) {
    var partialTerm = partialTerm || fullTerm;
    var result = this.cache.get(partialTerm);

    if (result == null) {
      if (partialTerm.length > 1) {
        if(result == undefined || result.length){
          return false
        } else {
          return this._lookupInCache(fullTerm, partialTerm.substr(0, partialTerm.length - 1), callback);
        }
        
      } else {
        return false;
      }
    } else {
      if (fullTerm != partialTerm) {
        result = this._localSearch(result, fullTerm);
        if(result.length < this.options.choices){
          return false;
        } else {
          this._storeInCache(fullTerm, null, result);
        }
      }
      callback(result.slice(0, this.options.choices));
      return true;
    }
  },
  
  _localSearch: function(data, term) {
    var exp = this.options.fuzzySearch ? new RegExp(term.fs_gsub(/./, ".*#{0}"), 'i') : new RegExp(term, 'i');
    var foundItems = new Array();
    
    //optimized for speed:
    var item = null;
    var name = null;
    for (var i = 0, len = data.length; i < len; ++i) {
      item = data[i];
      if (exp.test((typeof item == "object") ? item[this.options.searchKey] : item)) {
        foundItems.push(item);
      };
    }
    
    return foundItems;
  },
  
  _storeInCache: function(term, callback, data) {
    this.cache.set(term, data);
    if (callback) {
      callback(data.slice(0, this.options.choices));
    };
  }
});

Autocompleter.MultiValue = ProtoClass.create({
  options: $H({}),
  element: null,
  dataFetcher: null,
  
  createSelectedElement: function(id, title) {
    var closeLink = new FS_Element('a');
    closeLink.className = 'close-link';
    closeLink.observe('click', function(e) {
      this.removeEntry(e.element().up('li'));
      e.stop();
    }.bind(this));
    
    var hiddenValueField = new FS_Element('input', {type: 'hidden', value: id, id: id + "_"+ Math.round(Math.random() * 100) });
        hiddenValueField.name = this.name + '[]';
        
    var choice = new FS_Element('li', { choice_id: id });
        choice.className = 'choice';
    return choice.insert(('' + title).fs_escapeHTML()).insert(closeLink).insert(hiddenValueField);
  },
  
  initialize: function(element, dataFetcher, values, options) {
    var self = this;
    this.options = options || { };
    this.outputElement = $(element);
    this.name = this.outputElement.name;
    this.choices_visible = false;
    this.form = this.outputElement.up('form');
    this.dataFetcher = dataFetcher;
    this.active = false;
    this.acceptNewValues      = this.options.acceptNewValues || false;
    this.options.frequency    = this.options.frequency || 0.4;
    this.options.allowSpaces  = this.options.allowSpaces || false;
    this.options.minChars     = this.options.minChars || 2;
    this.options.tabindex     = this.options.tabindex || this.outputElement.readAttribute('tabindex') || '';
    this.options.placeHolder  = this.options.placeHolder || "";
    this.options.onShow       = this.options.onShow ||
      function(element, update) {
        if(!update.style.position || update.style.position=='absolute') {
          update.style.position = 'absolute';
          try {
            // To be changed later
            update.clonePosition(element, {setHeight: false, offsetTop: element.offsetHeight});            
          } catch(e) {
          }
        }
        Effect.Appear(update,{duration: 0.15});
      };
    this.options.onHide = this.options.onHide ||
      function(element, update){ new Effect.Fade(update,{duration: 0.15}) };

    // Editing code to trigger functions after element creation and deletion starts
    this.AddEntryCallback = this.options.AddEntryCallback || function(){};
    this.RemoveEntryCallback = this.options.RemoveEntryCallback || function(){};
    // Editing code to trigger functions after element creation and deletion ends
    
    this.searchField = new FS_Element('input', {type: 'text', autocomplete: 'off', tabindex: this.options.tabindex, placeholder: this.options.placeHolder});
    this.searchFieldItem = new FS_Element('li').update(this.searchField);
	 this.searchFieldItem.className = 'search_field_item';
    this.holder = new FS_Element('ul', {style: this.outputElement.readAttribute('style')}).update(this.searchFieldItem);
	 this.holder.className = 'multi_value_field';
    this.outputElement.insert({before: this.holder});
    this.outputElement.remove();
    
    this.choicesHolderList = new FS_Element('ul');
    this.choicesHolder = new FS_Element('div').update(this.choicesHolderList);
    this.choicesHolder.className = 'autocomplete';
    this.choicesHolder.style.position = 'absolute';
    this.holder.insert({after: this.choicesHolder});
    this.choicesHolder.hide();
    
    Event.observe(this.holder, 'click', Form.Element.focus.fs_curry(this.searchField));
    Event.observe(this.searchField, 'keydown', this.onSearchFieldKeyDown.fs_bindAsEventListener(this));
    if (this.acceptNewValues) {
      Event.observe(this.searchField, 'keyup', this.onSearchFieldKeyUp.fs_bindAsEventListener(this));
      Event.observe(this.searchField, 'blur', this.onSearchFieldBlur.fs_bindAsEventListener(this));
    };
    
    Event.observe(this.searchField, 'focus', this.getUpdatedChoices.fs_bindAsEventListener(this));
    Event.observe(this.searchField, 'focus', this.show.fs_bindAsEventListener(this));
    Event.observe(this.searchField, 'blur', this.hide.fs_bindAsEventListener(this));
    
    this.setEmptyValue();
    (values || []).each(function(value) {
      this.addEntry(this.getValue(value), this.getTitle(value));
    }, this);
  },
  
  show: function() {
    this.choices_visible = true;
    if (!this.choicesHolderList.empty()) {
      if(FS_Element.getStyle(this.choicesHolder, 'display')=='none') {
        this.options.onShow(this.holder, this.choicesHolder);
        jQuery(this.holder).parent().trigger('multivalue_dropdown_shown', {count: this.entryCount});
      }
    };
  },

  hide: function() { 
    this.stopIndicator();
    if(FS_Element.getStyle(this.choicesHolder, 'display')!='none') {
      this.options.onHide(this.element, this.choicesHolder);
      jQuery(this.holder).parent().trigger('multivalue_dropdown_hidden');
      this.choices_visible = false;
    }                   
    if(this.iefix) FS_Element.hide(this.iefix);
  },
  
  onSearchFieldKeyDown: function(event) {
    if(this.active) {
      switch(event.keyCode) {
       case Event.KEY_TAB:
       case Event.KEY_RETURN:
         this.selectEntry();
         event.stop();
       case Event.KEY_ESC:
         this.hide();
         this.active = false;
         event.stop();
         return;
       case Event.KEY_LEFT:
       case Event.KEY_RIGHT:
         return;
       case Event.KEY_UP:
         this.markPrevious();
         this.render();
         event.stop();
         return;
       case Event.KEY_DOWN:
         this.markNext();
         this.render();
         event.stop();
         return;
      }
    } else if(event.keyCode==Event.KEY_TAB || event.keyCode==Event.KEY_RETURN ||
              (Prototype.Browser.WebKit > 0 && event.keyCode == 0)) {
      return;
    } else if (event.keyCode==Event.KEY_BACKSPACE) {
      if (event.element().getValue().fs_blank()) {
        var tag = event.element().up('li.search_field_item').previous('li.choice');
        if (tag) {
          this.removeEntry(tag);
        }
      };
    }

    this.changed = true;
    this.hasFocus = true;

    if(this.observer) clearTimeout(this.observer);
      this.observer =
        setTimeout(this.onObserverEvent.bind(this), this.options.frequency*1000);
  },
  
  onSearchFieldKeyUp: function(event) {
    var newValue = '';
    if(event.keyCode == 188 || event.keyCode == 32) {
      var fieldValue = $F(event.element());
      var separatorIndex = 0;
      if (event.keyCode == 188) {
        separatorIndex = fieldValue.indexOf(',');
      } else if (event.keyCode == 32 && !this.options.allowSpaces) {
        separatorIndex = fieldValue.indexOf(' ');
      };
      newValue = fieldValue.substr(0, separatorIndex).toLowerCase().fs_strip();
    }

    if (!newValue.fs_blank()) {
      this.addEntry(newValue, newValue);
      event.element().value = fieldValue.substring(separatorIndex + 1, fieldValue.length);
    };
  },
   
  onSearchFieldBlur: function(event) {
    this.addNewValueFromSearchField.bind(this).fs_delay(0, event.element());
    if (this.choices_visible) { 
      this.selectEntry(); 
    } 
  },
  
  addNewValueFromSearchField: function(searchFieldElement) {
    var newValue = $F(searchFieldElement).fs_strip();
    if (!newValue.fs_blank()) {
      this.addEntry(newValue, newValue);
      searchFieldElement.value = '';
    };
  },

  onObserverEvent: function() {
    this.changed = false;
    this.tokenBounds = null;
    if(this.getToken().length>=this.options.minChars) {
      this.getUpdatedChoices();
    } else {
      this.active = false;
      this.hide();
    }
  },
  
  getToken: function() {
    return this.searchField.value;
  },

  markPrevious: function() {
    if(this.index > 0) this.index--;
      else this.index = this.entryCount-1;
  },

  markNext: function() {
    if(this.index < this.entryCount-1) this.index++;
      else this.index = 0;
  },

  getEntry: function(index) {
    return this.choicesHolderList.childNodes[index];
  },

  getCurrentEntry: function() {
    return this.getEntry(this.index);
  },
  
  selectEntry: function() {
    try{
      this.active = false;
      var element = this.getCurrentEntry();
      this.addEntry(element.choiceId, element.textContent || element.innerText, true);
      this.searchField.clear();
      this.searchField.focus();
    }catch(e){ }
  },

  addEntry: function(id, title, skip_separatorRegEx) {
    var items = [id],index,titleArr=[title];
    if(!skip_separatorRegEx && this.options.separatorRegEx){
        items = id.split(this.options.separatorRegEx);
        titleArr = title.split(this.options.separatorRegEx);
    }
    for(index=0;index<items.length;index++){
      id = items[index],title=titleArr[index];
      title = title || id;
      if (!this.selectedEntries().include('' + id)) {
        this.searchFieldItem.insert({before: this.createSelectedElement(id, title)});
      };
      var emptyValueField = this.emptyValueElement();
      if (emptyValueField) {
        emptyValueField.remove();
      };
    }
    jQuery(this.searchField).removeAttr('placeholder');
    this.AddEntryCallback();
  },
  
  removeEntry: function(entryElement) {
    entryElement = Object.isElement(entryElement) ? entryElement : this.holder.down("li[choice_id=" + entryElement + "]");
    if (entryElement) {
      this.RemoveEntryCallback(entryElement);
      entryElement.remove();
      if (this.selectedEntries().length == 0) {
        this.setEmptyValue();
        jQuery(this.searchField).attr('placeholder', this.options.placeHolder);
      };
    };
  },
  
  clear: function() {
    this.holder.select('li.choice').each(function(e) { this.removeEntry(e); }, this);
  },
  
  setEmptyValue: function() {
    if (!this.emptyValueElement()) {
		this.form.insert(jQuery("<input />").attr({ type:"hidden", name:this.name }).addClass("emptyValueField").get(0));
    };
  },
  
  emptyValueElement: function() {   
    return this.form.down("input.emptyValueField[name='" + this.name + "']");
  },
  
  selectedEntries: function() {
    return this.form.select("input[type=hidden][name='" + this.name + "[]']").map(function(entry) {return entry.value});
  },

  startIndicator: function() {},
  stopIndicator: function() {},

  getUpdatedChoices: function() {
    this.startIndicator();
    var term = this.getToken();
    if (term.length > 0) {
      this.dataFetcher(term, this.updateChoices.fs_curry(term).bind(this));
    } else {
      this.choicesHolderList.update();
    };
  },
  
  updateChoices: function(term, choices) {
    if(!this.changed && this.hasFocus) {
      this.entryCount = choices.length;
      
      this.choicesHolderList.innerHTML = '';
      choices.each(function(choice, choiceIndex) {
        this.choicesHolderList.insert(this.createChoiceElement(this.getValue(choice), this.getTitle(choice), choiceIndex, term));
      }.bind(this));
      
      for (var i = 0; i < this.entryCount; i++) {
        var entry = this.getEntry(i);
        entry.choiceIndex = i;
        this.addObservers(entry);
      }
      
      this.stopIndicator();
      this.index = 0;

      if(this.entryCount==1 && this.options.autoSelect) {
        this.selectEntry();
        this.hide();
      } else {
        this.render();
      }
    }
  },
  
  addObservers: function(element) {
    Event.observe(element, "mouseover", this.onHover.fs_bindAsEventListener(this));
    // Added as click event wasn't triggered in SLA Policy page in companies autocompleter
    // Event.observe(element, "click", this.onClick.bindAsEventListener(this)); captures trackpad 
    // touch event but fails to capture click event (ironic but true)
    // Hence click is replaced by
    // 1. mousedown is used to capture click 
    // 2. touchend to capture touch 
    Event.observe(element, "mousedown", this.onClick.fs_bindAsEventListener(this));
    Event.observe(element, "touchend", this.onClick.fs_bindAsEventListener(this));
  },

  onHover: function(event) {
    var element = Event.findElement(event, 'LI');
    if(this.index != element.autocompleteIndex)
    {
        this.index = element.autocompleteIndex;
        this.render();
    }
    Event.stop(event);
  },

  onClick: function(event) {
    var element = Event.findElement(event, 'LI');
    this.index = element.autocompleteIndex;
    this.selectEntry();
    this.hide();
  },

  createChoiceElement: function(id, title, choiceIndex, searchTerm) {
    var node = new FS_Element('li', { choice_id: id });
    node.innerHTML = ('' + title).fs_escapeHTML();
    node.choiceId = id;
    node.autocompleteIndex = choiceIndex;
    return node;
  },
  
  render: function() { 
    if(this.entryCount > 0) {
      for (var i = 0; i < this.entryCount; i++)
        this.index==i ?
          FS_Element.addClassName(this.getEntry(i),"selected") :
          FS_Element.removeClassName(this.getEntry(i),"selected");
      if(this.hasFocus) {
        this.show();
        this.active = true;
      }
    } else {
      this.active = false;
      this.hide();
    }
  },
  
  getTitle: function(obj) {
    return Object.isArray(obj) ? obj[0] : obj;
  },
  
  getValue: function(obj) {
    return Object.isArray(obj) ? obj[1] : obj;
  }
  
});

Autocompleter.PanedSearch = ProtoClass.create({
  options: $H({}),
  element: null,
  dataFetcher: null,
  
  initialize: function(element, dataFetcher, resultTemplate, resultPane, values, options) {
    this.options = options || { };
    this.resultTemplate = resultTemplate;
    var outputElement = $(element) || $$(element)[0];
    var result = $(resultPane) || $$(resultPane)[0];
    this.result = result;
    this.name = outputElement.name;
    this.dataFetcher = dataFetcher;
    this.active = false;
    this.acceptNewValues      = this.options.acceptNewValues || false;
    this.options.frequency    = this.options.frequency || 0.4;
    this.options.allowSpaces  = this.options.allowSpaces || false;
    this.options.minChars     = this.options.minChars || 2;
    this.options.tabindex     = this.options.tabindex || outputElement.readAttribute('tabindex') || '';
    this.options.onShow       = this.options.onShow ||
      function(element, update) {
        if(!update.style.position || update.style.position=='absolute') {
          update.style.position = 'absolute';
          try {
            // To be changed later
            update.clonePosition(element, {setHeight: false, offsetTop: element.offsetHeight});            
          } catch(e) {
          }
        }
        Effect.Appear(update,{duration: 0.15});
      };
    this.options.afterPaneShow = this.options.afterPaneShow || function(){};
    this.options.onHide = this.options.onHide ||
      function(element, update){/* TO DEFINE LATER */};

    this.searchField = outputElement;
    
    this.choicesHolderList = new FS_Element('ul');
    this.choicesHolder = new FS_Element('div').update(this.choicesHolderList);
    this.choicesHolder.className = 'autocompletepane';
    $(result).insert(this.choicesHolder);
    
    Event.observe(this.searchField, 'click', Form.Element.focus.fs_curry(this.searchField));
    Event.observe(this.searchField, 'keydown', this.onSearchFieldKeyDown.fs_bindAsEventListener(this));
    if (this.acceptNewValues) {
      Event.observe(this.searchField, 'keyup', this.onSearchFieldKeyUp.fs_bindAsEventListener(this));
    };
    
    Event.observe(this.searchField, 'focus', this.getUpdatedChoices.fs_bindAsEventListener(this));
    Event.observe(this.searchField, 'focus', this.show.fs_bindAsEventListener(this));
    Event.observe(this.searchField, 'blur', this.hide.fs_bindAsEventListener(this));
    
    (values || []).each(function(value) {
      this.addEntry(this.getValue(value), this.getTitle(value));
    }, this);
  },
  
  show: function() {
    if (!this.choicesHolderList.empty()) {
      this.choicesHolder.addClassName('sloading loading-small');
      if(FS_Element.getStyle(this.choicesHolder, 'display')=='none') {
        this.choicesHolder.update();
        this.options.onShow(this.holder, this.choicesHolder);
      }
    this.options.afterPaneShow();
    this.choicesHolder.removeClassName('sloading loading-small');
    };
  },

  hide: function() {
    this.stopIndicator();
    if(FS_Element.getStyle(this.choicesHolder, 'display')!='none') {
      this.options.onHide(this.element, this.choicesHolder);
    }
    if(this.iefix) FS_Element.hide(this.iefix);
  },
  
  onSearchFieldKeyDown: function(event) {
    if(this.active) {
      switch(event.keyCode) {
       case Event.KEY_TAB:
       case Event.KEY_RETURN:
         this.getEntry(this.index).click();
         event.stop();
       case Event.KEY_ESC:
         this.hide();
         this.active = false;
         event.stop();
         return;
       case Event.KEY_LEFT:
       case Event.KEY_RIGHT:
         return;
       case Event.KEY_UP:
         this.markPrevious();
         this.render();
         event.stop();
         return;
       case Event.KEY_DOWN:
         this.markNext();
         this.render();
         event.stop();
         return;
      }
    } else if(event.keyCode==Event.KEY_TAB || event.keyCode==Event.KEY_RETURN ||
              (Prototype.Browser.WebKit > 0 && event.keyCode == 0)) {
      return;
    } else if (event.keyCode==Event.KEY_BACKSPACE) {
      if (event.element().getValue().fs_blank()) {
          /* TO DEFINE LATER */
      };
    }

    this.changed = true;
    this.hasFocus = true;

    if(this.observer) clearTimeout(this.observer);
      this.observer =
        setTimeout(this.onObserverEvent.bind(this), this.options.frequency*1000);
  },
  
  onSearchFieldKeyUp: function(event) {
    var newValue = '';
    if(event.keyCode == 188 || event.keyCode == 32) {
      var fieldValue = $F(event.element());
      var separatorIndex = 0;
      if (event.keyCode == 188) {
        separatorIndex = fieldValue.indexOf(',');
      } else if (event.keyCode == 32 && !this.options.allowSpaces) {
        separatorIndex = fieldValue.indexOf(' ');
      };
      newValue = fieldValue.substr(0, separatorIndex).toLowerCase().fs_strip();
    }

    if (!newValue.fs_blank()) {
      this.addEntry(newValue, newValue);
      event.element().value = fieldValue.substring(separatorIndex + 1, fieldValue.length);
    };
  },

  onObserverEvent: function() {
    this.changed = false;
    this.tokenBounds = null;
    if(this.getToken().length>=this.options.minChars) {
      this.getUpdatedChoices();
    } else {
      this.active = false;
      this.hide();
    }
  },
  
  getToken: function() {
    return this.searchField.value;
  },

  markPrevious: function() {
    if(this.index > 0) this.index--;
      else this.index = this.entryCount-1;

    if ((this.getEntry(this.index).offsetTop+this.getEntry(this.index).getHeight()) < this.result.getHeight() )
      this.result.scrollTop -= this.getEntry(this.index).getHeight();
      if(this.index == this.entryCount-1)
        this.result.scrollTop = this.getEntry(0).getHeight()*this.entryCount
  },

  markNext: function() {
    if(this.index < this.entryCount-1) this.index++;
      else this.index = 0;
      if (((this.getEntry(this.index).offsetTop)+this.getEntry(this.index).getHeight()) > (this.result.getHeight() - 10))
      this.result.scrollTop += this.getEntry(this.index).getHeight();
      if((this.getEntry(this.index).offsetTop)+ this.getEntry(this.index).getHeight() == this.getEntry(0).getHeight()+this.getEntry(0).offsetTop)
        this.result.scrollTop = 0;
  },

  getEntry: function(index) {
    return this.choicesHolderList.childNodes[index];
  },

  getCurrentEntry: function() {
    return this.getEntry(this.index);
  },

  
  removeEntry: function(entryElement) {
    entryElement = Object.isElement(entryElement) ? entryElement : this.holder.down("li[choice_id=" + entryElement + "]");
    if (entryElement) {
      entryElement.remove();
      if (this.selectedEntries().length == 0) {
        this.setEmptyValue();
      };
    };
  },
  
  clear: function() {
    this.holder.select('li.choice').each(function(e) { this.removeEntry(e); }, this);
  },

  startIndicator: function() {},
  stopIndicator: function() {},

  getUpdatedChoices: function() {
    this.startIndicator();
    var term = this.getToken();
    if (term.length > 0) {
      this.dataFetcher(term, this.updateChoices.fs_curry(term).bind(this));
    } else {
      this.choicesHolderList.update();
    };
  },
  
  updateChoices: function(term, choices) {
    if(!this.changed && this.hasFocus) {
      this.entryCount = choices.length;
      
      this.choicesHolderList.innerHTML = '';
      choices.each(function(choice, choiceIndex) {
        this.choicesHolderList.insert(this.createChoiceElement(choice, choiceIndex, term));
      }.bind(this));
      
      for (var i = 0; i < this.entryCount; i++) {
        var entry = this.getEntry(i);
        entry.choiceIndex = i;
        this.addObservers(entry);
      }
      
      this.stopIndicator();
      this.index = 0;

      if(this.entryCount==1 && this.options.autoSelect) {
        this.selectEntry();
        this.hide();
      } else {
        this.render();
      }
    }
  },
  
  addObservers: function(element) {
    Event.observe(element, "mouseover", this.onHover.fs_bindAsEventListener(this));
    Event.observe(element, "click", this.onClick.fs_bindAsEventListener(this));
  },

  onHover: function(event) {

  },

  onClick: function(event) {
    var element = Event.findElement(event, 'LI');
    this.index = element.autocompleteIndex;
  },

  createChoiceElement: function(choice, choiceIndex, searchTerm) {
    var node = this.resultTemplate.evaluate(choice);
    node.choiceId = choice.id || choiceIndex;
    node.autocompleteIndex = choiceIndex;
    return node;
  },
  
  render: function() {
    if(this.entryCount > 0) {
      for (var i = 0; i < this.entryCount; i++)
        this.index==i ?
          FS_Element.addClassName(this.getEntry(i),"selected") :
          FS_Element.removeClassName(this.getEntry(i),"selected");
      if(this.hasFocus) {
        this.show();
        this.active = true;
      }
    } else {
      this.active = false;
      this.hide();
      this.choicesHolderList.update('<div class="list-noinfo">'+I18n.t('js_translations.no_match_results')+'</div>');
    }
  }
});

Autocompleter.DomainBasedSearch = ProtoClass.create(Autocompleter.MultiValue,{
  domain: null,
  filterDomain: null,
  domainBasedFilter: null,
  selectedDomains: null,
  allDomains: null,
  entryCount: null,

  initialize: function($super, element, dataFetcher, values, options) {
    $super(element, dataFetcher, values, options);

    this.domainBasedFilter = this.form.getAttribute("data-domain-based-filter");
    if(this.domainBasedFilter === 'true'){
      this.domain = new FS_Element('div', {class: 'email-domains', id: 'domain-based-results'});
      this.filterDomain = new FS_Element('label', { id: 'filter-domain'});
      this.filterDomain.innerText = I18n.t('js_translations.filter_domain');
      this.domainPlaceholder = new FS_Element('label', { class: 'domain-placeholder'});
      this.domainPlaceholder.innerText = I18n.t('js_translations.domain_placeholder');
      this.selectedDomains = new FS_Element('ul', {class: 'selected-domains'})
      this.selectedDomains.insert(this.domainPlaceholder);
      this.domain.insert(this.selectedDomains);
      this.allDomains = new FS_Element('ul', {class: 'all-domains'});
      this.domain.insert(this.allDomains);
      this.choicesHolderList.insert({before: this.domain});
      this.domain.insert({before: this.filterDomain});
      this.filterDomain.addEventListener('mousedown', function(e) { e.stop(); }.bind(this));
      this.domain.addEventListener('mousedown', function(e) { e.stop(); }.bind(this));
    }
  },

  updateChoices: function(term, choices) {
    if(!this.changed && this.hasFocus) {
      var domains = [], domain;
      this.entryCount = choices.length;
      this.choicesHolderList.innerHTML = '';
      jQuery(this.domain).toggleClass('hide', this.entryCount <= 1);
      jQuery(this.filterDomain).toggleClass('hide', this.entryCount <= 1);
      if(this.domainBasedFilter === 'true' && this.entryCount > 1){
        this.allDomains.innerHTML = '';
        this.selectedDomains.innerHTML = '';
        jQuery(this.domainPlaceholder).removeClass('hide');
        this.selectedDomains.insert(this.domainPlaceholder);
        choices.each(function(choice, choiceIndex) {
          domain = this.getDomain(choice[0]);
          if (!domains.includes(domain)) { 
            domains.push(domain); 
            this.allDomains.insert(this.createDomainElement(this.getValue(domain), this.getTitle(domain), choiceIndex));
        }}.bind(this));
      }

      choices.each(function(choice, choiceIndex) {
        this.choicesHolderList.insert(this.createChoiceElement(this.getValue(choice), this.getTitle(choice), choiceIndex, term));
      }.bind(this));
      
      for (var i = 0; i < this.entryCount; i++) {
        var entry = this.getEntry(i);
        entry.choiceIndex = i;
        this.addObservers(entry);
      }
      
      this.stopIndicator();
      this.index = 0;

      if(this.entryCount==1 && this.options.autoSelect) {
        this.selectEntry();
        this.hide();
      } else {
        this.render();
      }
    }
  },

  createDomainElement: function(id, title, choiceIndex) {
    var node = new FS_Element('li', { domain_id: id, class: 'domain'}), addLink = new FS_Element('a', {'class': 'add-link'});
    node.innerHTML = ('' + title).fs_escapeHTML();
    node.domainId = id;
    node.addEventListener('mousedown', function(e){ 
      this.updateDomainResults(node);
      e.stop();
    }.bind(this));
    node.insert(addLink);
    return node;
  },

  createSelectedDomain: function(domainElement) {
    var domain, domainId, closeLink = new FS_Element('a', {'class': 'close-link'});
    closeLink.addEventListener('mousedown', function(e) {
      domainId = e.element().up('li').domainId
      this.removeEntry(e.element().up('li'));
      this.hideUnselectedDomains(domainId);
      domainElement.classList.remove('hide');
      e.stop();
    }.bind(this));
    domain = new FS_Element('li', { domain_id: domainElement.innerText, class: 'selected'});
    domain.addEventListener('mousedown', function(e) {
      e.stop();
    }.bind(this));
    domain.domainId = domainElement.innerText
    domain.insert(('' + domainElement.innerText).fs_escapeHTML()).insert(closeLink)
    domainElement.addClassName('hide');
    this.selectedDomains.insert(domain);
  },
  
  showselectedDomainElements: function() {
    var domains = [];
    this.selectedDomains.querySelectorAll('li').forEach( function(li) { domains.push(li.domainId) })
    this.choicesHolderList.querySelectorAll('.domain').forEach(  function(choice) { 
      jQuery(choice).toggleClass('hide', !domains.includes(choice.getAttribute('domain')));
    });
  },

  hideUnselectedDomains: function(domain) { 
    if(!this.selectedDomains.querySelectorAll('.selected').length){
      jQuery(this.domainPlaceholder).removeClass('hide');
      jQuery(this.choicesHolderList).find('.domain').removeClass('hide');
    }else{
      jQuery(this.choicesHolderList).find("[domain='"+domain+"']").addClass('hide');
    }
  },

  updateDomainResults: function(domainElement){
    jQuery(this.choicesHolderList).find('.selected').removeClass('selected');
    this.createSelectedDomain(domainElement);
    this.showselectedDomainElements();
    jQuery(this.domainPlaceholder).toggleClass('hide', this.selectedDomains.querySelectorAll('.selected').length > 0);
  },

  createChoiceElement: function(id, title, choiceIndex, searchTerm) {
    var node = new FS_Element('li', { choice_id: id, class: 'domain', domain: this.getDomain(title) });
    node.innerHTML = title.fs_escapeHTML();
    node.choiceId = id;
    node.autocompleteIndex = choiceIndex;
    return node;
  },

  getDomain: function(email) {
    const regexForDomain = /@(.+)>/;
    return (email.substring(email.lastIndexOf("@"))).match(regexForDomain)[1];
  }
});
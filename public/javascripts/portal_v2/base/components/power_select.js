/* 

  Desc
  * Power Select / select2 Replacement with Accessibility compliance
  * Uses plain javascript, still can be accessed as jQuery Fn
  * As per the standards mentioned in https://www.w3.org/TR/wai-aria-practices-1.1/#combobox

  Detailed Info available at https://confluence.freshworks.com/pages/viewpage.action?pageId=242293801

  Multiselect AddFreeText Events:
    * seperators and TAB events in KEYDOWN event
    * ENTER Key addition in KEYUP event
    * On every render of multiple selected list, event for delete is reattached
*/

var DEFAULT_POWER_SELECT_CONFIG = {
  closeOnSelect: true,
  minCharToSearch: 2,
  placeholder: I18n.t('portal.search.title'),
  className: '',
  escapeMarkup: false,
  addFreeText: false,
  seperators: [','],
  noResultsText: I18n.t('portal.search.no_results'),
  // loadingText: I18n.t('portal.loading'),
  validateFreeText: function() { return true },
  autocomplete: false,
  retainEnteredValue: false,
  value: '',
  bottomOffset: 300,
  customLookup: false,
  neglectPromiseTimeout: false
  // setTemplateData: function(optObj, domOpt) {} to set additional template data
};
//*Used in debouncedCleanUp for debouncing clean-up method invocation
var selectCleanUpTimeout;
var PowerSelect = function(config) {
  this.debouncedCleanUp();
  this.setConfig(config);

  this.events = {
    CLICK: 'click',
    KEYDOWN: 'keydown',
    KEYUP: 'keyup',
    FOCUS: 'focus',
    BLUR: 'focusout',             // relatedTarget is not supported for 'blur' on IE
    CHANGE: 'change',
    MOUSEMOVE: 'mousemove',
    SCROLL: 'scroll'
  };

  this.NAV_KEYS = [40, 38, 27];

  this.elementId = CURR_RANDOM++;
  if(CURR_PAGE_CONTEXT.select === undefined)
    CURR_PAGE_CONTEXT.select = {};
  CURR_PAGE_CONTEXT.select[this.elementId.toString()] = this;
  this.config.el.setAttribute('data-power-select-id', this.elementId);
  
  this.init();
}

PowerSelect.prototype = {

  // Initializes the component
  init: function() {

    this.isRemote = (this.config.ajax !== undefined);
    this.isMultiple = (this.config.el.getAttribute('multiple') == "multiple"); // using multiple attr on select tag with options
    this.isMultiselect = this.config.multiselect || this.isMultiple;

    this.selectedOption = {
      text: this.config.value
    };
    this.selectedRemoteText = this.config.value;

    this.valueList = [];
    this.getOptIDs = this.config.getOptIDs || false; // flag to send array of IDs instead of text
    this.idValues = []; // stores array of selected opt IDs instead of text
    this.remoteData = [];
    this.options = [];
    this.isActive = false;
    
    this.labelElement = document.querySelector('label[for="' + (this.config.autocomplete ? this.config.inputId : this.config.el.id) + '"]');

    this.label = I18n.t('portal.aria.open_options', {label: this.getLabel()});

    if(!this.isRemote && !this.isMultiselect) {
      this.config.el.style.display = "none";
    } 
    (!this.isRemote) ? this.constructOptions() : null;

    this.render();
    this.setDomElement();
    this.searchTextbox.value = this.selectedOption.text;

    if(this.options.length){
      if(this.isMultiple){
        if(this.options.length == this.config.valueList.length){
          this.optsContainer.innerHTML = '<p>' + this.config.noResultsText + '</p>';
          this.optsContainer.classList.add('no-results');
        }
        else{
          var non_selected_values = [], selected_values = this.config.valueList;
          for(var i = 0; i < this.options.length; i++){
            if(!selected_values.includes(this.options[i].val))
              non_selected_values.push(this.options[i]);
          }
          this.renderOptions(non_selected_values, false);
        }
      }
      else{
        this.renderOptions(this.options, true);
      }
    }
    else{
      this.optsContainer.innerHTML = "";
    }
    
    if(this.isMultiselect && this.config.valueList !== undefined) {
      this.valueList = this.config.valueList;
      this.renderMultiSelect(this.isMultiple);
      if(this.isMultiple)
        jQuery(this.config.el).val(this.config.valueList);
    }

    if(this.isMultiple){
      this.container.classList.add('ps-multiple'); // used for validation
      this.config.el.classList.add('ps-multiple');
    }
    
    this.detachContainerEvents();
    this.initEvents();
    
    if(this.config.el.getAttribute('disabled')) this.enable(false);
    triggerFSEvent({
      event   : FSEVENTS.SELECTINITIATED,
      element : this.config.el
    });
  },

  // Getting Config from both DOM and from the options
  setConfig: function(config) {
    var domAttributes = config.el.attributes;
    var dataConfig = {}

    for (var i = 0; i < domAttributes.length; i++) {
      var attr = domAttributes[i];
      if(attr.name.indexOf('data-') === 0)
        dataConfig[attr.name.replace('data-','')] = config.el.getAttribute(attr.name)
    };
    this.config = Object.assign({}, DEFAULT_POWER_SELECT_CONFIG, dataConfig, config);
  },

  //Only for single-select. Multiselect uses valueList / []; [] is truthy in JS and would wrongly append options (Category Item, Sample).
  appendRetainedSingleSelectOption: function(selectedVal) {
    var el = this.config.el;
    var isSingleSelect = !this.isMultiselect && !this.isMultiple;
    var hasMeaningfulSelectedValue = selectedVal != null && String(selectedVal) !== '';
    var isSourceElementASelectElement = el.tagName === 'SELECT';
    var isSelectedOptionNotAvailableInDOM = el.getElementsByTagName('option').length && !el.querySelector('option[value="' + String(selectedVal).replace(/"/g, '\\"') + '"]');
    
    if (isSingleSelect && hasMeaningfulSelectedValue && isSourceElementASelectElement && isSelectedOptionNotAvailableInDOM) {
      var displayText = selectedVal;
      var newOpt = new Option(displayText, selectedVal, false, true);
      el.appendChild(newOpt);
    }
  },

  // Construct options data from the <select> DOM option values
  constructOptions: function() {
    var domOpts = this.config.el.getElementsByTagName('option');
    var selectedVal = this.config.el.value || this.config.value;
    this.appendRetainedSingleSelectOption(selectedVal);

    var multiselectValues = [];
    for(var i=0; i<domOpts.length; i++) {
      var optObj = {
        val: domOpts[i].value, 
        text: domOpts[i].innerText, 
        searchString: domOpts[i].innerText.toLowerCase(),
        className: domOpts[i].className,
        index: i
      }

      // to add multiselect selected option
      var isMultiselectOption = domOpts[i].selected === true || (this.config.valueList != undefined && this.config.valueList.includes(domOpts[i].value));

      if(domOpts[i].value === selectedVal || isMultiselectOption) {
        if(!this.isMultiple)
          optObj.selected = true;
        
        this.optionsSelectedIndex = i;
        this.selectedOption = optObj;
        multiselectValues.push(domOpts[i].value);
      }

      if (this.config.setTemplateData) {
        this.config.setTemplateData(optObj, domOpts[i]);
      }

      this.options.push(optObj);
    }
    if(this.isMultiple){
      this.config.valueList = multiselectValues;
    }
  },

  // Caches Frequently used DOM elements
  setDomElement: function() {
    this.container        = document.getElementById("power-select-" + this.elementId);
    this.optsContainer    = this.container.getElementsByClassName('power-select-options-container')[0];
    this.trigger          = this.container.getElementsByClassName('power-select-trigger')[0];
    this.searchTextbox    = this.container.getElementsByClassName('search-select')[0];
    this.btnOpenOptions   = this.container.getElementsByClassName('open-options')[0];
    this.multiselectList  = this.config.listContainer || this.container.getElementsByClassName('multiselect-list')[0] ;
  },

  // renders the component in the same level as the <select> tag
  render: function() {
    var powerSelectContainer = document.createElement('div');
    powerSelectContainer.className = this.getClassName();
    powerSelectContainer.id = "power-select-" + this.elementId;

    var required = this.config.el.getAttribute('required');
    var elementData = {
      label: this.label,
      elementId: this.elementId,
      config: this.config,
      isRemote: this.isRemote,
      required: required,
      isMultiselect: this.isMultiselect
    };

    if (this.config.selectedOptionTemplate && this.config.setTemplateData) {
      this.config.setTemplateData(elementData, this.selectedOption, 'selected');
    }

    powerSelectContainer.innerHTML = COMPONENT_TEMPLATES.power_select(elementData);

    if(this.isMultiple){
      this.config.el.style.display = "none";
      this.config.el.parentNode.insertBefore(powerSelectContainer, this.config.el);
    }
    else if(this.isRemote || this.isMultiselect)
        this.config.el.appendChild(powerSelectContainer);
    else
      this.config.el.parentNode.insertBefore(powerSelectContainer, this.config.el);
      
  },

  // Renders the given options in the option container
  renderOptions: function(options, scrollToFocus) {
    this.optsContainer.innerHTML = COMPONENT_TEMPLATES.power_select_options({
      options: options,
      elementId: this.elementId,
      optionTemplate: this.config.optionTemplate
    });
    this.optsList = this.optsContainer.getElementsByClassName('power-select-option');

    if(scrollToFocus) this.scrollToOption();

    if(this.isMultiple && this.optsList.length){
      this.optsList[0].classList.add('hasFocus');
    }

    this.setActiveDescendant();
  },

  renderMultiSelect: function(isInit) {
    var values_list = this.valueList,
        allOptions = this.options;
    
    if(this.isMultiple){
      var vlist = []; // pass option text to multiselect instead of val
      this.valueList.each(function(selectedVal) {
        allOptions.filter(function(opt) { // doing this to retain selected opts order
          return opt.val === selectedVal && vlist.push(opt.text);
        });
      });
      values_list = vlist;
    }
    this.multiselectList.classList.add('ps-multiselect-list');
    this.multiselectList.innerHTML = COMPONENT_TEMPLATES.power_select_multiselect({
      options: values_list,
      escapeMarkup: this.config.escapeMarkup
    });

    this.setInputWidth();

    this.searchTextbox.value = "";
    
    if(!(this.isMultiple && isInit == true)){ // prevent this on pageload
      this.searchTextbox.focus();
      this.trigger.classList.add('focussed');
    }
  },

  setInputWidth: function() {
    var paddingOffset = 15;

    // Resetting the width of the input element
    this.searchTextbox.style.width = '0px';

    var remainingWidth = this.container.offsetWidth - this.searchTextbox.offsetLeft;
    this.searchTextbox.style.width = remainingWidth - paddingOffset + 'px';
  },

  // Event Handlers with context binding
  setEventHandlers: function() {
    this.closeHandler = this.closeOptionContainer.bind(this);
    this.keyboardSelectHandler = this.detectKeyboardTrigger.bind(this);
    this.openHandler = this.openDropdown.bind(this);
    this.srTriggerHandler = this.srTrigger.bind(this);
    this.searchHanlder = this.search.bind(this);
    this.keyEventsHandler = this.keyEvents.bind(this);
    this.updatefocusOptionHandler = this.updatefocusOption.bind(this);
    this.onSelectHandler = this.onSelect.bind(this);
    this.deleteOptionHandler = this.deleteSelectedOption.bind(this);
  },

  // All events regarding this componnent is initialized
  initEvents: function() {
    this.setEventHandlers(); 
    this.attachContainerEvents();
    if(!this.isRemote) this.detectParentChange();
  },

  attachContainerEvents: function() {
    // Trigger Div Events 
    this.trigger.addEventListener(this.events.KEYDOWN, this.keyboardSelectHandler, true);
    this.trigger.addEventListener(this.events.CLICK, this.srTriggerHandler, true);

    if(this.labelElement)
      this.labelElement.addEventListener(this.events.CLICK, this.srTriggerHandler, true);

    if(!this.isRemote) {
      this.btnOpenOptions.addEventListener(this.events.CLICK, this.srTriggerHandler, true);
      this.btnOpenOptions.removeEventListener(this.events.FOCUS, this.updateLabel.bind(this), true);
    }

    if(this.isMultiselect)
      this.multiselectList.addEventListener(this.events.CLICK, this.deleteOptionHandler, true);

    // Search Text Events
    this.searchTextbox.addEventListener(this.events.FOCUS, this.openHandler, true);
    this.searchTextbox.addEventListener(this.events.BLUR, this.closeHandler, true);
    if (this.config.enableDebounce){
      var delay = this.config.debounceDelay || 300;
      this.searchTextbox.addEventListener(this.events.KEYUP, debounce(this.searchHanlder, delay), true);
    }else{
      this.searchTextbox.addEventListener(this.events.KEYUP, this.searchHanlder, true);
    }
    
    this.searchTextbox.addEventListener(this.events.KEYDOWN, this.keyEventsHandler, true);

    // Options Evnets
    this.optsContainer.addEventListener(this.events.CLICK, this.onSelectHandler, true);
    this.optsContainer.addEventListener(this.events.MOUSEMOVE, this.updatefocusOptionHandler, true);

    if(this.config.customLookup && TEMP_FLAGS.lazy_load_dropdown_options) {
      this.optsContainer.addEventListener(this.events.SCROLL, debounce(this.checkVisibility.bind(this), 500), true);
    }

    this.eventsAttached = true;
  },

  updateLabel: function() {
    this.btnOpenOptions.setAria('label', this.getLabel());
  },
  checkVisibility: function(el) {
    var loadMoreElement = el.target.lastElementChild, bounding, isLoaderMorePresent, isWithinVerticalViewPort, isWithinHorizontalViewPort;
    if(loadMoreElement) {
      bounding = loadMoreElement.getBoundingClientRect();
      isLoaderMorePresent = loadMoreElement.classList.contains('power-select-option-load-more');
      isWithinVerticalViewPort = bounding.top >= 0 && bounding.bottom <= window.innerHeight;
      isWithinHorizontalViewPort = bounding.left >= 0 && bounding.right <= window.innerWidth;
    }

    if (isLoaderMorePresent && isWithinVerticalViewPort && isWithinHorizontalViewPort) {
      return this.loadMore();
    }
  },

  // Identify any changes in the parent select element
  detectParentChange: function() {
    this.updateDomHandler = this.updateDom.bind(this);
    this.config.el.onchange = this.updateDomHandler;
  },

  // Updates the whole instance by reinitiating
  updateDom: function(e) {
    if(e.srcElement !== this.searchTextbox) {     // For Retaining Change trigger from Multiselect options
      this.container.parentNode.removeChild(this.container);
      this.init();
    }
  },

  // For updating the plugin config
  update: function(config) {
    if(config)
      this.config = Object.assign({}, this.config, config);
    this.updateDom();
  },

  // Screen Reader Trigger - A Dummy trigger for opening combobox using screen reader
  srTrigger: function(e) {
    if(!(this.isMultiselect && e.target.classList.contains('remove-option'))) {
      e.preventDefault();
      e.stopImmediatePropagation();
      this.searchTextbox.focus();
    }
  },

  // Displays the dropdown and sets necessary attributes
  openDropdown: function() {
    if(!this.isActive) {
      this.setDropdownPosition();
      /**
       * Invoking this.selectTextBoxContent within requestAnimationFrame instead of setTimeout to prevent UI flicker
       * when rapidly selecting options in multiple dropdowns, especially when the main thread is busy.
       * 
       * For example, if there are 50 additional child items containing the same dropdowns as the parent,
       * quickly selecting options in the parent's dropdowns may cause flickering.
       * This happens because the main thread is occupied updating the child items' dropdowns 
       * (parentChildAutoFill), and this.selectTextBoxContent gets executed later, 
       * which focuses the element and triggers openDropdown, causing a loop that results in flicker.
      */
      // setTimeout(this.selectTextBoxContent.bind(this), 0);
      requestAnimationFrame(this.selectTextBoxContent.bind(this));
      if(!this.isRemote) {
        setAria(this.searchTextbox, 'hidden', '');
        this.setActive();
      }
      this.trigger.classList.add('focussed');
      if(this.config.preFetchOptions){
        this.initRemoteRequest();
      }
    }
  },

  // Scrolls into the selcted option
  scrollToOption: function() {
    var focusElem = this.optsContainer.querySelector('.hasFocus')
    focusElem && this.scrollInto(focusElem);
  },

  // Scrolling the option into the viewport - with workaround for Safari browser (scrollIntoView is not completely supported)
  scrollInto: function(elem) {
    var userAgent = window.navigator.userAgent.toLowerCase();
    if((userAgent.indexOf('safari') > 0 && userAgent.indexOf('chrome') < 0) || !!document.documentMode == true) {
      elem.focus();
      if(this.isActive) {
        var searchTextbox = this.searchTextbox;
        setTimeout(function() {
          searchTextbox.focus();
        }, 0);
      }
    }
    else 
      elem.scrollIntoView({block: "nearest"}); 
  },

  // Opens the dropdown and set necessary variables
  setActive: function() {
    this.container.classList.add('active');
    this.isActive = true;
    setAria(this.searchTextbox, 'expanded', true);
    this.scrollToOption();
    triggerFSEvent({
      event   : FSEVENTS.SELECTOPEN,
      element : this.config.el
    });
  },

  setInactive: function() {
    this.container.classList.remove('active');
    this.isActive = false;
    setAria(this.searchTextbox, 'expanded', false);
    triggerFSEvent({
      event   : FSEVENTS.SELECTCLOSE,
      element : this.config.el
    });
  },

  /* Sets the dropdown options position top or bottom 
     based on the location of the el in the dom */
  setDropdownPosition: function() {
    if((window.innerHeight - this.trigger.getBoundingClientRect().top) < this.config.bottomOffset)
      this.optsContainer.classList.add('top');
    else
      this.optsContainer.classList.remove('top');
  },

  // Selects the text in the search Textbox
  selectTextBoxContent: function() {
    this.searchTextbox.select();
    this.searchTextbox.classList.add('text-highlighted');
  },

  // Move the focus to the given option element
  focusOption: function(elem, avoidScroll) {

    if(elem === undefined || elem === null) return;

    var activeElem = this.optsContainer.getElementsByClassName('hasFocus')[0];
    if(activeElem) activeElem.classList.remove('hasFocus');

    elem.classList.add('hasFocus');
    this.optsContainer.classList.remove('key-event');
    
    // For Detecting if it is a keyboard triggered focus or mouse triggered
    if(!avoidScroll) {
      var optsContainer = this.optsContainer;

      this.optsContainer.classList.add('key-event');
      this.scrollInto(elem);
      
      clearTimeout(this.clearKeyClass);
      this.clearKeyClass = setTimeout(function() {
        optsContainer.classList.remove('key-event');
      }, 300);

    } 

    this.setActiveDescendant();
  },

  // Triggers on change in origin 'Select' element using Keyboard
  updatefocusOption: function(e) {
    if(!this.optsContainer.classList.contains('key-event') && e.currentTarget !== e.target)
        this.focusOption(this.getTargetOption(e.target), true);
  },

  // Choses the option of given letter on keyboard press from trigger
  detectKeyboardTrigger: function(e) {
    if(!this.isActive && e.keyCode !== KEYS.ESC && !e.target.classList.contains('remove-option')) {

      if((this.isNavKey(e.keyCode) || e.keyCode === KEYS.ENTER || e.keyCode === KEYS.SPACE)) {
        e.preventDefault();
        this.searchTextbox.focus();
      } 
      else {
        this.selectByLetter(e.key);
      }

    }
    if(this.isMultiselect && this.config.addFreeText 
       && ((this.config.seperators.includes(e.key)) || (e.keyCode === KEYS.TAB))) {
      this.addTextInMultiSelect();
      if(this.config.seperators.includes(e.key))
        e.preventDefault();
    }
  },

  // Update the selected option by typed letter
  selectByLetter: function(key) {
    var filteredOptions = this.filterByFirstLetter(key.toLowerCase());

    if(filteredOptions.length) {
      var selectedInFilteredIndex = 0;
      filteredOptions.map(function(opt, i) { 
        if(opt.selected) {
          selectedInFilteredIndex = i + 1;
        }
      });

      var selectOpt = filteredOptions.slice(selectedInFilteredIndex)[0] || filteredOptions[0];
      this.optsContainer.querySelector('[data-index="' + selectOpt.index + '"]').click();
    }
  },

  // Returns filtered options based on the given letter as first
  filterByFirstLetter: function(ltr) {
    return this.options.filter(function(opt) {
      return opt.text[0].toLowerCase() === ltr
    });
  },

  /* 
    * Event Listener: Keydown
    * Handles Navigation in the options or initates search / filter
  */
  keyEvents: function(e) {
    var activeElem = this.optsContainer.getElementsByClassName('hasFocus')[0];
    
    switch(e.keyCode) {

      // On Pressing Enter
      case KEYS.ENTER:
        e.preventDefault();
        if(activeElem) activeElem.click();
        else if(this.isMultiselect && this.config.addFreeText) this.addTextInMultiSelect();
        break;
        
      // Down Arrow navigation on Options
      case KEYS.DOWN:
        if(activeElem) {
          var nextOpt = activeElem.nextElementSibling;
          this.focusOption((nextOpt) ? nextOpt : this.optsList[0]);
        }
        else
          this.focusOption(this.optsList[0]);
        e.preventDefault();
        break;

      // Up Arrow navigation on Options
      case KEYS.UP:
        if(activeElem) {
          var prevOpt = activeElem.previousElementSibling;
          this.focusOption((prevOpt) ? prevOpt : this.optsList[this.optsList.length - 1]);
        }
        e.preventDefault();
        break;

      // Close Options on Esc 
      case KEYS.ESC:
        if(this.isMultiple)
          this.closeOptionContainer();
        
        this.trigger.focus();
        e.stopPropagation();
        break;
    }
  },

  // Initiate Local / Remote Search
  search: function(e) {
    if(!this.isNavKey(e.keyCode))
      (this.isRemote) ? this.initRemoteRequest(e) : this.filter(e);
  },

  // Filters the options based on the search text
  filter: function() {
    var val = this.searchTextbox.value;

    if(
        !(this.searchTextbox.classList.contains('text-highlighted') &&
          this.selectedOption.text === val)
      ) 
    {
        val = val.toLowerCase();
        this.searchTextbox.classList.toggle('hasText', val.length);

        if(this.isMultiple){
          var selected_values = this.valueList;
          var filteredOpts = this.options.filter(function(opt) {
            return selected_values.indexOf(opt.val) == -1 && opt.searchString.indexOf(val) > -1 ;
          });
        }
        else{
          var filteredOpts = this.options.filter(function(opt) {
            return opt.searchString.indexOf(val) > -1 ;
          });
        }
          
        this.searchTextbox.classList.remove('text-highlighted');
        
        (filteredOpts.length) ?
          this.renderOptions(filteredOpts, false) :
          (!(this.isMultiselect && this.config.addFreeText)) ?
            (this.optsContainer.innerHTML = '<p>' + this.config.noResultsText + '</p>') : null;
    }
  },

  // Set necessary variables for remote Request
  initRemoteRequest: function() {
    var val = this.searchTextbox.value;

    if((val.length >= this.config.minCharToSearch && this.previousSearchTerm !== val) || (this.config.preFetchOptions && !val)) {
      var ajaxOptions = Object.assign({},this.config.ajax);
      ajaxOptions.data = ajaxOptions.data(val);
      this.previousSearchTerm = val;

      if(!this.isActive) this.setActive();
      this.container.classList.add('loading');
      if(this.optsContainer.classList.contains('no-results')) {
        this.optsContainer.classList.remove('no-results');
        this.optsContainer.innerHTML = "";
      }
      if(this.config.loadingText){
        this.optsContainer.innerHTML = '<p>' + this.config.loadingText + '</p>';
      }else{
        this.optsContainer.innerHTML = "";
      }
      this.optsList = [];
      this.remoteData = [];
      var remoteRequest = this.remoteRequest.bind(this)

      // Debounce
      clearTimeout(this.remoteTimerFn);
      this.remoteTimerFn = setTimeout(function() {
        remoteRequest(ajaxOptions);
      }, 500);
    } else if(val.length < this.config.minCharToSearch) {
      this.setInactive();
    }
  },

  // Makes API call using "performServerCall"
  remoteRequest: function(ajaxOptions) {
    var remoteCall = performServerCall(ajaxOptions, this.config.neglectPromiseTimeout);
    var templateData = this.config.templateData;
    var renderRemoteData = this.renderRemoteData.bind(this);
    var optsContainer = this.optsContainer;
    var container = this.container;
    var loadingText = this.config.noResultsText;
      
    remoteCall.then(function(data) {
      var remoteData = (typeof templateData === 'function') ? templateData(data) : data;
      container.classList.remove('loading');
      renderRemoteData(remoteData, { nextPageLink: data.next_page_link });
    });

    remoteCall.catch(function(err) {
      // console.log(err);
      if (err && err.statusText == 'abort') { return; }
      container.classList.remove('loading');
      optsContainer.innerHTML = '<p>' + loadingText + '</p>';
    });
  },

  //load More method triggers when lazy_load_dropdown_options is true and api response has next_page_link(lego response)
  //currently it is used only to custom object lookup dropdown options
  loadMore: function() {
    var ajaxOptions, loadMoreOption, renderRemoteData;
    var templateData = this.config.templateData;
    this.isLoading = true;
    ajaxOptions = Object.assign({},this.config.ajax);
    ajaxOptions.data = Object.assign({}, ajaxOptions.data(this.searchTextbox.value), {'next_page_link': encodeURIComponent(this.nextPageLink)});
    loadMoreOption = this.optsContainer.querySelector('.power-select-option-load-more');
    loadMoreOption.textContent = I18n.t("portal.aria.notifications.loading");
    renderRemoteData = this.renderRemoteData.bind(this);
    performServerCall(ajaxOptions, this.config.neglectPromiseTimeout).then(function(data) {
      var remoteData = (typeof templateData === 'function') ? templateData(data) : data;
      renderRemoteData(remoteData,{ nextPageLink: data.next_page_link, isPaginatedData: true});
    });
  },

  /**
   * Renders the data from the API
   * @param {Array} remoteData - response value from the api '/lookup_choices'
   * @param {Object} 
   * nextPageLink - next set of link to fetch options, 
   * isPaginatedData - used to differentiate whether we need to add/append dropdown options to existing option
  **/
  renderRemoteData: function(remoteData, params) {
    var optsContainerChildLength = this.optsContainer.children.length;
    //api response value might not match business rules set options, if api has nextPageLlink, we shouldn't show no results
    //it should call next pagelink to fetch next set of options
    var remoteDataExcludingSelected = remoteData.filter(function(opt) {
      var selectedText = opt.val || opt.text || opt.displayText;
      return this.valueList.indexOf(selectedText) === -1;
    }.bind(this)); //exclude the selected value(s) in the dropdown
    var showEmptyState = params.isPaginatedData 
                            ? !remoteDataExcludingSelected.length && !optsContainerChildLength && !params.nextPageLink
                            :  !remoteDataExcludingSelected.length;
    if(showEmptyState) {
      this.optsContainer.innerHTML = '<p>' + this.config.noResultsText + '</p>';
      this.optsContainer.classList.add('no-results');
      return true;
    }

    //reducing -1 because 'load more' option got added to the options list
    optsContainerChildLength = params.isPaginatedData ? (optsContainerChildLength-1): 0;
    remoteDataExcludingSelected = remoteDataExcludingSelected.map(function(opt, i) {
      return Object.assign({}, opt, { index: optsContainerChildLength + i });
    });
    this.remoteData = params.isPaginatedData ? this.remoteData.concat(remoteDataExcludingSelected) : remoteDataExcludingSelected;
    this.nextPageLink = params.nextPageLink;

    this.optsContainer.innerHTML  = COMPONENT_TEMPLATES.power_select_options({
      options: this.remoteData,
      elementId: this.elementId,
      escapeMarkup: this.config.escapeMarkup,
      optionTemplate: this.config.optionTemplate
    });

    this.optsList = this.optsContainer.getElementsByClassName('power-select-option');
    triggerFSEvent({
      event   : FSEVENTS.SELECTREMOTEDATARENDERED,
      element : this.config.el
    });

    if(params.nextPageLink) {
      var loadMoreElement = `<li class="power-select-option power-select-option-load-more"></li>`;
      this.optsContainer.insertAdjacentHTML('beforeend',loadMoreElement);
      if(this.optsContainer.scrollHeight < this.optsContainer.clientHeight) {
        //loadMore method triggers when we didn't have scroll because of business rules applied set options
        //since nextPageLink is true, we need to fetch next set of options
        this.loadMore();
      }
    }
  },

  // Sets the selected value from the list of options
  onSelect: function(e) {
    e.stopImmediatePropagation();
    var optionElement = this.getTargetOption(e.target);
    if(!optionElement) {
      return; // clicking on the options container directly, without clicking on the options should do nothing
    }
    if(!this.isRemote) {
      var option = e.target;
      if (!option.matches('.power-select-option')) {
        option = option.closest('.power-select-option');
      }
      var index = parseInt(option.getAttribute('data-index'));

      if(this.optionsSelectedIndex != null || this.optionsSelectedIndex != undefined)
        delete this.options[this.optionsSelectedIndex]['selected'];

      if(!this.isMultiple)
        this.options[index]['selected'] = true;
      
      this.selectedOption = this.options[index];
      this.optionsSelectedIndex = index;

      this.config.el.value = this.selectedOption.val;
      
      this.closeOptionContainer();
      this.trigger.focus();
    }else if(typeof (this.config.customOnOptionSelect) === 'function'){
      this.config.customOnOptionSelect(e, this);
      return false;
    }
    else {
      this.onRemoteOptionSelect(e);
    }

    this.handleMultiSelect();

    if (this.config.selectedOptionTemplate && this.config.setTemplateData) {
      var selectedOptionTemplateData = {};
      this.config.setTemplateData(selectedOptionTemplateData, this.selectedOption, 'selected');
      var template = PARTIALS[this.config.selectedOptionTemplate](selectedOptionTemplateData)
      jQuery(this.config.el).parent().find('.selected-option-template').html(template);
    }
    
    this.sendChange({ 
      el: e.target,
      data: this.isMultiselect ? (this.getOptIDs ? this.idValues : this.valueList) : this.selectedOption
    });
  },

  // Sets the search input value using selected value
  onRemoteOptionSelect: function(e) {
    var targetElement = this.getTargetOption(e.target);
    var index = parseInt(targetElement.getAttribute('data-index'));

    this.selectedOption = this.remoteData[index];
    this.optionsSelectedIndex = index;
    this.selectedRemoteText = this.selectedOption.displayText || targetElement.innerText.trim();
    
    if(!this.isMultiselect)
      this.searchTextbox.value = this.selectedRemoteText;

    this.setInactive();

    if(this.config.closeOnSelect) {
      this.closeOptionContainer();
      this.searchTextbox.blur();
    }
      
  },

  handleMultiSelect: function() {
    if(this.isMultiple && !this.valueList.includes(this.selectedOption.val)) {
      this.valueList.push(this.selectedOption.val);
      this.renderMultiSelect();
    }
    else if(this.isMultiselect && !this.valueList.includes(this.selectedOption.text)) {
      this.getOptIDs && this.idValues.push(this.selectedOption.id);
      this.valueList.push(this.selectedOption.displayText || this.selectedOption.text);
      this.renderMultiSelect();
    } 
    else if(this.isRemote && this.valueList.includes(this.selectedOption.text)) {
      this.searchTextbox.value = "";
      this.searchTextbox.focus();
    }
    if(this.isMultiple){
      jQuery(this.config.el).val(this.valueList);
    }
  },

  // Add Free text in mulitselect values list
  addTextInMultiSelect: function() {
    var separatorRegExp = new RegExp('[' + this.config.seperators.join('') + ']+');
    var values = this.searchTextbox.value.split(separatorRegExp);

    values.forEach(function(val) {
      val = val.trim();
  
      if(val.length && !this.valueList.includes(val) && this.config.validateFreeText(val)) {
        this.valueList.push(val);
      }
    }.bind(this));

    this.searchTextbox.value = "";
    this.closeOptionContainer();
    this.renderMultiSelect();
    this.sendChange({
      data: this.valueList

    });
  },

  // Delete the value from ValueList - Only for Multiselect
  deleteSelectedOption: function(e) {
    if(e.target.classList.contains('remove-option')) {
      var index = (e.target.getAttribute('data-index') !== null) ? e.target.getAttribute('data-index') : e.target.parentElement.getAttribute('data-index')
      this.valueList.splice(parseInt(index),1);
      this.getOptIDs && this.idValues.splice(parseInt(index),1);
      
      if(this.isMultiple){
        if(this.options.length == this.valueList.length){
          this.optsContainer.innerHTML = '<p>' + this.config.noResultsText + '</p>';
          this.optsContainer.classList.add('no-results');
        }
        else{
          var non_selected_values = [], selected_values = this.valueList;
          for(var i = 0; i < this.options.length; i++){
            if(!selected_values.includes(this.options[i].val))
              non_selected_values.push(this.options[i]);
          }
          this.renderOptions(non_selected_values, false);
        }
        jQuery(this.config.el).val(this.valueList);
      }

      this.renderMultiSelect();
      this.sendChange({
        data: this.valueList
      });
    }
  },

  // Closes the combobox and sets the necessary aria attributes
  closeOptionContainer: function(e) {
    const hasNewlyFocusedElement = e && e.relatedTarget;
    const optionInFocus = hasNewlyFocusedElement && e.relatedTarget.classList.contains('power-select-option-'+this.elementId);
    const optionsContainerInFocus = hasNewlyFocusedElement && e.relatedTarget.id === `options-container-${this.elementId}`;
    
    if(!(optionInFocus || optionsContainerInFocus)) {

      if(this.isRemote) {
        (!(this.config.autocomplete || this.retainEnteredValue)) ? this.searchTextbox.value = this.selectedRemoteText || "" : null;
        this.previousSearchTerm = null;
      } else {
        
        if(this.isMultiple){
          if(this.options.length == this.valueList.length){
            this.optsContainer.innerHTML = '<p>' + this.config.noResultsText + '</p>';
            this.optsContainer.classList.add('no-results');
          }
          else{
            var non_selected_values = [], selected_values = (this.valueList).concat(!e && this.selectedOption.val || []);
            for(var i = 0; i < this.options.length; i++){
              if(!selected_values.includes(this.options[i].val))
                non_selected_values.push(this.options[i]);
            }
            this.renderOptions(non_selected_values, false);

            if(this.config.closeOnSelect) {
              this.searchTextbox.blur();
            }
          }
        }
        else{
          this.renderOptions(this.options, false);
        }
        this.searchTextbox.value = this.selectedOption.text;
        setAria(this.searchTextbox, 'hidden', 'true');
      }

      if(this.isMultiselect) this.searchTextbox.value = "";

      this.setInactive();

      if(this.btnOpenOptions)
        this.btnOpenOptions.setAria('label', this.label + ' ' + this.searchTextbox.value); 

      this.container.classList.remove('loading');
      this.searchTextbox.classList.remove('hasText');
      this.trigger.classList.remove('focussed');
      setAria(this.searchTextbox, 'expanded', false);
      this.setActiveDescendant();

      // Validate on any change 
      if(this.config.el.getAttribute('data-validate'))
        jQuery(this.config.el.getAttribute('data-validate-on') || this.config.el).valid();
    }

    // When clicking on the scrollbar or directly on the options container (empty spaces), do not close the container and move the focus back to the input element
    if (optionsContainerInFocus) {
      this.searchTextbox.focus();
    }
  },

  sendChange: function(detail) {
    if((!this.isRemote && !this.isMultiselect) || this.isMultiple) {
      this.config.el.onchange = null;
      triggerEvent(this.config.el, 'change', detail);
      this.detectParentChange();
    }
    else {
      var newEvent = new CustomEvent('update', detail);
      this.config.el.dispatchEvent(newEvent);
    }
  },

  detachContainerEvents: function() {
    if(this.eventsAttached) {
      // Trigger Div Events 
      this.trigger.removeEventListener(this.events.KEYDOWN, this.keyboardSelectHandler, true);
      this.trigger.removeEventListener(this.events.CLICK, this.srTriggerHandler, true);
    
      if(!this.isRemote) 
        this.btnOpenOptions.removeEventListener(this.events.CLICK, this.srTriggerHandler, true);
    
      // Search Text Events
      this.searchTextbox.removeEventListener(this.events.FOCUS, this.openHandler, true);
      this.searchTextbox.removeEventListener(this.events.BLUR, this.closeHandler, true);
      this.searchTextbox.removeEventListener(this.events.KEYUP, this.searchHanlder, true);
      this.searchTextbox.removeEventListener(this.events.KEYDOWN, this.keyEventsHandler, true);
    
      // Options Evnets
      this.optsContainer.removeEventListener(this.events.CLICK, this.onSelectHandler, true);
      this.optsContainer.removeEventListener(this.events.MOUSEMOVE, this.updatefocusOptionHandler, true);

      if(this.config.customLookup && TEMP_FLAGS.lazy_load_dropdown_options) {
        this.optsContainer.removeEventListener(this.events.SCROLL, this.checkVisibility, true);
      }

      this.eventsAttached = false;
    }
  },

  // Returns Boolean - Identifies that it is a Nav Key or not
  isNavKey: function(keyCode) {
    return this.NAV_KEYS.includes(keyCode);
  },

  // Get the label of the origin Select Element
  getLabel: function() {
    var label = [];
    document.querySelectorAll('label[for="' + (this.config.autocomplete ? this.config.inputId : this.config.el.id) + '"]').forEach(function(labelElem) {
      label.push(labelElem.innerText);
    });
    
    label = (label.length) ? label.join(', ') : null;

    var ariaLabel = this.config.el.getAttribute('aria-label');

    var ariaLabelledById = this.config.el.getAttribute('aria-labelledby'), ariaLabelledBy = null;
    if(ariaLabelledById && document.getElementById(ariaLabelledById)) 
      ariaLabelledBy = document.getElementById(ariaLabelledById).innerText;

    return label || ariaLabel || ariaLabelledBy || '';
  },

  getClassName: function() {
    var classList = ['power-select', 'power-select-container'];
    (this.config.className) ? classList.push(this.config.className) : null;
    (this.isMultiselect) ? classList.push('multiselect') : null;
    (this.config.addFreeText) ? classList.push('freetext') : null;
    (this.isRemote) ? classList.push('remote') : null;
    (this.config.autocomplete) ? classList.push('autocomplete') : null;
    return classList.join(' ');
  },

  // Find the option nearest to the given DOM Element
  getTargetOption: function(target) {
    return (target.classList.contains('power-select-option-' + this.elementId)) ? target : target.closest('.power-select-option');
  },
 
  // Sets and Resets the activedescendant value
  setActiveDescendant: function() {
    var selectedElem = this.optsContainer.getElementsByClassName('hasFocus')[0] || this.optsContainer.getElementsByClassName('selected')[0];
    setAria(this.searchTextbox, 'activedescendant', ((selectedElem) ? selectedElem.id : ''));
  },
  
  // Events from jQuery 
  enable: function(canEnable) {
    canEnable = (canEnable === undefined) ? true : canEnable;
    
    if(canEnable)
      this.container.classList.remove('disabled');
    else
      this.container.classList.add('disabled');

    if(this.container.classList.contains('disabled')) {
      this.detachContainerEvents();
      this.searchTextbox.setAttribute('disabled', true);
      this.trigger.removeAttribute('tabindex');

      if(this.btnOpenOptions) this.btnOpenOptions.setAttribute('disabled', true);
      if(this.isActive) this.closeOptionContainer();
    }
    else if(!this.eventsAttached) {
      this.attachContainerEvents();
      this.searchTextbox.removeAttribute('disabled');
      this.trigger.setAttribute('tabindex', 0);
      if(this.btnOpenOptions) this.btnOpenOptions.removeAttribute('disabled');
    }
  },

  disable: function() {
    this.enable(false);
  },

  // Update the validation mapping
  validated: function() {
    var invalid = this.config.el.getAttribute('aria-invalid');
    var describedBy = this.config.el.getAttribute('aria-describedby');

    this.btnOpenOptions.removeAttribute('aria-invalid');
    this.btnOpenOptions.removeAttribute('aria-describedby');

    if(invalid)
      this.btnOpenOptions.setAria('invalid', invalid);

    if(describedBy)
      this.btnOpenOptions.setAria('describedby', describedBy);
  },

  destroy: function() {
    this.detachContainerEvents();
    this.container.remove();
  },

  cleanUpInactive: function() {
    var selectElements=document.querySelectorAll('[data-power-select-id]');
    var selectElemById = {};
    selectElements.forEach(function(node){
      selectElemById[node.dataset.powerSelectId] = node;
    });
    
    for (selectId in CURR_PAGE_CONTEXT.select){
      if(!selectElemById[selectId]){
        CURR_PAGE_CONTEXT.select[selectId] = null;
      }
    }
  },


  popItemFromValueList: function() {
    if(this.valueList && this.valueList.length) {
      this.valueList.pop();
      this.renderMultiSelect();
    }
  },
  
  clearValues: function() {
    this.selectedRemoteText = '';
    this.selectedOption = null;
    this.optionsSelectedIndex = null;
  },

  setSearchFieldValue: function(value) {
    this.selectedOption = value;
    this.searchTextbox.value = this.unescapeHtml(value.text ? value.text.trim() : '');
    this.sendChange({
      data: this.selectedOption
    });
  },

  setMultiSelectSearchValue: function(idValues, valueList) {
    if (this.getOptIDs) {
      this.idValues = $.extend([], idValues);
    }
    this.valueList = $.extend([], valueList);
    
    this.multiselectList.classList.add('ps-multiselect-list');
    this.multiselectList.innerHTML = COMPONENT_TEMPLATES.power_select_multiselect({
      options: valueList,
      escapeMarkup: this.config.escapeMarkup
    });

    this.setInputWidth();

    this.searchTextbox.value = "";

    this.sendChange({
      data: this.getOptIDs ? this.idValues : this.valueList
    });
  },

  unescapeHtml: function(string) {
    var element = document.createElement('span');
    element.innerHTML = string;
    return element.innerText;
  },
  debouncedCleanUp: function(delay){
    delay = delay || 200; //ms

    if(selectCleanUpTimeout){
      clearTimeout(selectCleanUpTimeout);
    }
    
    selectCleanUpTimeout = setTimeout(function(){
      this.cleanUpInactive();
    }.bind(this), delay) 
  }
}

// To get the context of the power-select from the selectTag
$.fn.extend({
  powerselect: function() {
    var returnParam = null;
    var args = arguments;
    $(this).each(function() {
      var id = $(this).attr('data-power-select-id');
      if(id === undefined) {
        config = args[0] || {}
        config.el = this
        new PowerSelect(config);
      } 
      else if(typeof args[0] === "string") {
        var powerSelect = CURR_PAGE_CONTEXT.select[parseInt(id)];
        switch (args[0]) {
          case 'enable':
            powerSelect.enable(true);
            break;
        
          case 'disable':
            powerSelect.enable(false);
            break;

          case 'container':
            returnParam = $(powerSelect.container);
            break;

          case 'value':
            returnParam = (powerSelect.isMultiselect) ? (powerSelect.getOptIDs ? powerSelect.idValues : powerSelect.valueList) : powerSelect.selectedOption
            break;

          case 'updateLabel':
            powerSelect.updateLabel();
            break;

          case 'validated':
            powerSelect.validated();
            break;
          
          case 'destroy':
            powerSelect.destroy();
            break;

          case 'setSearchFieldValue':
            powerSelect.setSearchFieldValue(args[1]);
            break;
          
          case 'setMultiSelectSearchValue':
            powerSelect.setMultiSelectSearchValue(args[1], args[2]);
            break;

          case 'idValues':
            returnParam = powerSelect.idValues;
            break;

          case 'valueList':
            returnParam = powerSelect.valueList;
            break;

          case 'selectedOption':
            returnParam = powerSelect.selectedOption;
            break;
          case 'popItem':
            returnParam = null;
            powerSelect.popItemFromValueList();
            break;

          case 'clear':
            returnParam = null;
            powerSelect.clearValues();
            break;

          default:
            console.error("Undefined method call - " + args[0]);
            break;
        }
      }
      else {
        returnParam = CURR_PAGE_CONTEXT.select[parseInt(id)];;
      }
    });

    if(returnParam)
      return returnParam
  }
})

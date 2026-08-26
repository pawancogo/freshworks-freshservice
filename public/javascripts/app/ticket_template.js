var ticket_template_chosen=0;
var TicketTemplate = {
  init: function(){
    this.bindEvents();
    this.initLocalStorage();
  },
  destroy: function(){
    this.unBindEvents();
  },
  unBindEvents: function(){
      jQuery('body').off('.ticket_template');
      jQuery("#template-wrapper").off('.ticket_template');
      jQuery('form#apply_template_form').unbind(".ticket_template");
  },
  bindEvents: function(){
    this.templateSubmitCallback();
    // Event for clicking select template
    jQuery('body').on('click.ticket_template', '[data-action="select-template"]', function(e){
      jQuery("#loading-box").find('span.loading-text').text(I18n.t("js_translations.apply_on_form"));
      e.stopPropagation();
      jQuery("#filter-template").val("");
      jQuery("#template-wrapper").toggleClass('active');
      this.getTemplateData("initload");
    }.bind(this));
    //Event for clicking document to close the template popup
    jQuery('body').on('click.ticket_template', function(event){
      var src = event.srcElement || event.target;
      var srcEle = jQuery(src).attr('id');
      if(jQuery('#template-wrapper').hasClass('active') && srcEle !== "filter-template"){
        jQuery("#template-wrapper").removeClass('active');
      }
    });
    // Event for clicking on template list
    jQuery("#template-wrapper").on('click.ticket_template', 'li', function(event){
        var src = event.srcElement || event.target;
			var curElem = jQuery(src);
			this.swapTemplate(curElem);
      ticket_template_chosen = 1;
		}.bind(this));

    jQuery('body').on('keyup.ticket_template', '#filter-template', function(e){
      e.stopPropagation();
      var isKeyAllowed = this.checkAllowedKeys(e.keyCode);
      if(isKeyAllowed){
        debounce(this.getTemplateData("keypress"), 10000);
      }
    }.bind(this));
  },
  initLocalStorage: function(){
    var initarray = [];
    if(window.localStorage && !localStorage.getItem('recent-tmpl')){
      localStorage.setItem('recent-tmpl', ItilUtil.protoJSONStringify(initarray));
    }
  },
  checkAllowedKeys: function(keyCode){
    if(keyCode === 37 || keyCode === 38 || keyCode === 39 || keyCode === 40 || keyCode === 13){
      return false;
    }
    return true;
  },
  hideSearchBox: function(){
    var $filterWrapper = jQuery(".filter-wrapper");
    if($filterWrapper.is(':visible')){
      $filterWrapper.addClass('hide');
    }
  },
  showSearchBox: function(){
    var $filterWrapper = jQuery(".filter-wrapper");
    if($filterWrapper.hasClass('hide')){
      $filterWrapper.removeClass('hide');
    }
  },
  getTemplateData: function(event){
    var recentTemplate = this.getRecentTemplate(), loadParams = "";
    var recentTemplateArray = JSON.parse(JSON.parse(recentTemplate));
    if(recentTemplateArray.length > 0){
      loadParams = {recent_ids: JSON.parse(recentTemplate)};
    }
    var searchUrl = "/itil/ticket_templates/search_templates",
        loadUrl = "/itil/ticket_templates/accessible_templates";
        searchString = jQuery("#filter-template").val().trim(),
        searchParams = {search_string: searchString},
        params = ((event === 'keypress' && searchString !== "") ? searchParams : loadParams),
        endpoint = ((event === 'keypress' && searchString !== "") ? searchUrl : loadUrl),
        _this = this, xhr = "";
        if(xhr && xhr.readyState != 4){
             xhr.abort();
         }
      xhr = jQuery.ajax({
        url: endpoint,
        data: params,
        beforeSend: function(){
          jQuery("#template-loading").show();
          jQuery("#template-items").hide();
          if(event !== 'keypress'){
            _this.hideSearchBox();
          }
        },
        success: function(data){
          data["previlage"] = jQuery("#template_previlage").val();
          data['istmplAvailable'] = jQuery("#template_count").val();
          if(event === 'keypress'){
            data["event"] = 'search';
          }
          var len = data.all_acc_templates.length + (data.recent_templates ? data.recent_templates.length : 0);
          jQuery("#template-loading").hide();
          jQuery("#template-items").show();
          var tmpl = JST["app/template/ticket_template"]({
              data: data
          });
          jQuery("#template-items").removeClass('sloading').html(tmpl);
          if(len >= 10 && event !=='keypress' ){
            _this.showSearchBox();
          }
          jQuery('[data-picklist]').scrollTop(0);
          _this.enablePicklist();
          if(ticket_template_chosen){
            jQuery("#template-items .recent+.tkt-tmpl.recent-tmpl").addClass("selected_template");
          }
        },
        error: function(){

        }
      })
  },
  cloneCompanyField: function(){
    // Cloning select box for retaining
    this.requesterCompany = jQuery(".default_company").clone();
    this.requesterCompanyVal = jQuery(".default_company").find('select.select2').val();
    // Deleting generated selected, sice we can't able to destroy it.
    this.requesterCompany.find('div.select2').remove();
  },
  newTicketHooks: function(){
    var $dynamic_values = jQuery("#dynamic_values");
    CreateTicket.unBindEvents();
    this.createHiddenElement('requester_email', jQuery("#helpdesk_ticket_email").val(), $dynamic_values);
    this.createHiddenElement('cc_email', this.generateCcMail(), $dynamic_values);
    // this.cloneCompanyField();
  },
  composeTicketHooks: function(){
    var $dynamic_values = jQuery("#dynamic_values");
    ComposeEmail.unbindEvents();
    this.createHiddenElement('config_emails', jQuery("#helpdesk_ticket_email_config_id").val(), $dynamic_values);
    this.createHiddenElement('requester_email', jQuery("#helpdesk_ticket_email").val(), $dynamic_values);
    this.createHiddenElement('cc_email', this.generateCcMail(), $dynamic_values);
    // this.cloneCompanyField();
  },
  showLoader: function(){
    if(jQuery('.loading-template').hasClass('hide')){
      jQuery('.loading-template').removeClass('hide');
    }
  },
  hideLoader: function(){
    jQuery('.loading-template').addClass('hide');
  },
  createHiddenElement: function(fieldName, val, appendForm){
    jQuery('<input>').attr({
      type: 'hidden',
      value: val,
      name: fieldName
    }).appendTo(appendForm);
  },
  generateCcMail: function(){
    var cc_email = [];
    jQuery("[name='cc_emails[]']").each(function(){
      cc_email.push(jQuery(this).val());
    });
    return cc_email;
  },
  getRecentTemplate: function(){
    if(window.localStorage && localStorage.getItem('recent-tmpl')){
      return localStorage.getItem('recent-tmpl');
    }
  },
  enablePicklist: function(){
    var _this = this;
    jQuery("#filter-template").pickList({
  		listId: jQuery("#template-items"),
  		callback: function(){
  			var activeElem = jQuery("#template-items li.active");
  			_this.swapTemplate(activeElem);
  		}
	 });
 },
 swapTemplate: function(elem){
   var id = $(elem).data('id');
   this.setRecentTemplate(id);
   var requesterId = jQuery("#helpdesk_ticket_requester_id").val(),
       requesterValue = jQuery("#helpdesk_ticket_email").val();
    App.requesterId = requesterId;
    App.requesterValue = requesterValue;

   if(id){
     jQuery("input#template_id").val('').val(id);
     jQuery("#dynamic_values").empty();
     this.showLoader();
     if(CreateTicket && App.namespace === "helpdesk/tickets/new"){
       this.newTicketHooks();
     }
   }
   jQuery("#template-wrapper").removeClass('active');
   jQuery('form#apply_template_form').submit();
   window.cc_auto_com=null; //re-init cc autocomplete
 },
 templateSubmitCallback: function(){
   var _this = this;
   jQuery('form#apply_template_form').bind("ajax:complete.ticket_template", function(){
     jQuery("#helpdesk_ticket_email")
        .data("initialRequester", App.requesterValue)
        .data("initialRequesterid", App.requesterId)
        .val(App.requesterValue);
    jQuery("#helpdesk_ticket_requester_id").val(App.requesterId);
     jQuery("#ticket-fields-wrapper").find('.default_company').remove();
     // _this.requesterCompany.insertAfter(jQuery(".default_requester"));
     // _this.requesterCompany.find('select').val(_this.requesterCompanyVal).trigger('change');
     jQuery("#helpdesk_ticket_status").trigger('change');
     jQuery("#loading-box").find('span.loading-text').text("Template Applied");
     jQuery(document).trigger("activateMKPApps");
     setTimeout(function(){
       _this.hideLoader();
     }, 250);
   });
 },
  setCCEmailField: function () {
    //Checks if there was value in cc field before template was selected and if yes repopulates it on template change.
    var cc_value = jQuery("#dynamic_values input[name='cc_email']").val();
    if (cc_value && cc_value.length > 0) {
      jQuery('#add_cc_btn').trigger('click');
      cc_value.split(',').forEach(function (item) {
        window.cc_auto_com.addEntry(item, item, true)
      });
    }
  },
  isTemplateSelected: function () {
    //Checking if template was selected
    return ticket_template_chosen;
  },
 setRecentTemplate: function(id){
   if(window.localStorage){
     var recent = localStorage.getItem('recent-tmpl') ? JSON.parse(JSON.parse(localStorage.getItem('recent-tmpl'))) : [],
     templateIndex = recent.indexOf(id);
     if(recent.length > 10){
       recent.pop();
     }
     if(templateIndex === -1){
       recent.unshift(id);
     }else{
       recent.splice(templateIndex, 1);
       recent.unshift(id);
     }
     localStorage.setItem('recent-tmpl', ItilUtil.protoJSONStringify(recent));
   }
 }
};

// DEBOUNCE technique based on underscore
function debounce(func, wait, immediate) {
	var timeout;
	return function() {
		var context = this, args = arguments;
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

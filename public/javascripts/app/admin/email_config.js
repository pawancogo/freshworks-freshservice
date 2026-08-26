var EmailConfig = ProtoClass.create({
  initialize: function(options){
    this.mailbox_data = options.mailbox_data;
    this.oauth_imap_fields = options.oauth_imap_fields;
    this.oauth_smtp_fields = options.oauth_smtp_fields;
    this.other_imap_fields = options.other_imap_fields;
    this.other_smtp_fields = options.other_smtp_fields;
    this.oauth_gmail_constant = options.oauth_gmail_constant;
    this.oauth_microsoft_constant = options.oauth_microsoft_constant;
    this.gmail_oauth_url = options.gmail_oauth_url;
    this.microsoft_oauth_url = options.microsoft_oauth_url;
    this.mailbox_class_name = options.mailbox_class_name;
    this.ms_graph_api_enabled = options.ms_graph_api_enabled;
    this.oauth_microsoft_graph_constant = options.oauth_microsoft_graph_constant;
    this.is_edit_ms_flow = options.is_edit_ms_flow;
    this.is_ms_graph_selected = options.is_ms_graph_selected;
  },

  init: function(isOnboarding){

    jQuery(".custom_mailbox_main #useAnotherAccount, #CustomMailbox #useAnotherAccount").on("click", function (){
      var oauth_element = jQuery(email_config.getElementQueryData(" .domain-icon.disabled"));
      if(oauth_element.length && oauth_element.attr("id") != "other" && jQuery('#reply_to_id').valid()){
        email_config.initiateOauth(oauth_element[0], isOnboarding);
      }
    });

    jQuery(".domain-icon").on("click", function() {
      if(jQuery(email_config.getReplyEmail()).valid()) {
        if(email_config.ms_graph_api_enabled && this.id === 'outlook') {
          jQuery("#open-outlook-oauth-select-modal").trigger("click");
          return;
        }
        email_config.initiateOauth(this, isOnboarding);
      }
    });
    email_config['email_alert_template'] = this.loadEmailErrorAlertTemplate;

    if(this.ms_graph_api_enabled) {
      jQuery(document).on("click", "#outlook-oauth-select-modal-submit", function() {
        var microsoftOauthUrl = email_config.microsoft_oauth_url;
        var outlookOauthOption = jQuery("[name='outlook-oauth-option']:checked").val();
        if(outlookOauthOption === 'ms-graph') {
          microsoftOauthUrl += "&connection_type=ms-graph"
        }
        email_config.handleOauth(microsoftOauthUrl, isOnboarding);
      });
    }
  },

  getReplyEmail: function(){
    var is_modal = jQuery(".custom_mailbox_main");
    var reply_email;
    if(is_modal.length && is_modal[0].offsetParent !== null){
       reply_email = ".custom_mailbox_main #reply_to_id";
    } else {
      reply_email = ".admin-page#reply_to_id";
    }
    return reply_email;
  },

  checkGetStartedModalPresence: function(){
    var isModalElement = ItilUtil.sessionStorage.get('gs_ec_oauth_enabled');
    if(isModalElement != null && isModalElement){
        sessionStorage.setItem('gs_ec_oauth_info', ItilUtil.protoJSONStringify(this.mailbox_data))
        email_config.mailbox_data = null;
        return true;
    }
    return false;
  },

  handleOAUTHRedirection: function(mailbox_data, class_name){
    if(mailbox_data === null) return false;
    email_config.mailbox_class_name = class_name;
    if(mailbox_data.hasOwnProperty("verified") && mailbox_data["verified"]){
      jQuery(email_config.getElementQueryData(" .domain-icon.disabled")).removeClass("disabled");
      email_config.setUserInputValues();
      email_config.setOauthMailBoxSettings(mailbox_data);
      // on click listeners for edit oauth flow
      jQuery('.edit-imap-oauth').on('click', function() {
        email_config.editMailboxSettings('#imap_oauth', '#incoming_mailbox_settings', email_config.other_imap_fields, '#outgoing_mail_settings');
        jQuery('#email_config_imap_mailbox_attributes_authentication_plain').prop('checked', true); // to select plain authentication as default
      });
      jQuery('.edit-smtp-oauth').on('click', function() {
        email_config.editMailboxSettings('#smtp_oauth', '#outgoing_mail_settings', email_config.other_smtp_fields, '#incoming_mailbox_settings');
        jQuery('#email_config_smtp_mailbox_attributes_authentication_plain').prop('checked', true);
      });
    }
    if(email_config.ms_graph_api_enabled && email_config.is_edit_ms_flow){
      email_config.disableMsSettingsToggle();
    }
    return true;
  },

  // Method to update domain icon when user clicked edit oauth mailbox settings
  updateDomainIcon: function(mailboxElement) {
    const queryString = window.location.href.fs_toQueryParams();
    if(queryString['scope'] === 'outgoing_only' || !jQuery(email_config.getElementQueryData(' #OtherMailbox ' + mailboxElement + ' .oauth-container')).length) {
      jQuery(email_config.getElementQueryData(' .domain-icon.disabled')).removeClass('disabled');
      jQuery(email_config.getElementQueryData(' #profileInfo')).hide();
      jQuery(email_config.getElementQueryData(' .domain-icon#other')).addClass('disabled');
    }
  },

  // Method to update edit basic auth setting when user clicked edit oauth settings
  editMailboxSettings: function(oauth, id, htmlData, mailboxElementId) {
    jQuery('.twipsy.fade.above.in').remove();
    jQuery(email_config.getElementQueryData(' ' + oauth)).val("false");
    jQuery(email_config.getElementQueryData(' #OtherMailbox ' + id)).replaceWith(htmlData);
    email_config.updateDomainIcon(mailboxElementId);
  },
  
  getElementQueryData: function(data){
    return this.mailbox_class_name.concat(data);
  },

  hideIncomingMailBoxSettings: function(){
    jQuery(email_config.getElementQueryData(" #OtherMailbox #incoming_mailbox_settings")).slideToggle(500);
  },

  // Store current session user input data
  updateSessionStorage: function(){
      var currentSettings = {};
      var reply_to_id = "#reply_to_id";
      if(this.mailbox_class_name === ".custom_mailbox_main"){
        reply_to_id = email_config.getElementQueryData(" #reply_to_id");
      }
      var keys = ["#email_config_name", reply_to_id, "#email_config_group_id", "#email_config_department_id"];
      var value;
      for(element of keys){
          value = jQuery(element).val();
          if(value !== undefined && value.length > 0){
              currentSettings[element] = value;
          }
      }
      var delete_from_server = email_config.getElementQueryData(" #email_config_imap_mailbox_attributes_delete_from_server");
      if(jQuery(delete_from_server).prop("checked")){
        currentSettings[delete_from_server] = true;
      }
      if(Object.keys(currentSettings).length){
          sessionStorage.setItem('email_config_info', ItilUtil.protoJSONStringify(currentSettings));
      }
      if(this.mailbox_class_name === ".custom_mailbox_main"){
        sessionStorage.setItem('gs_ec_oauth_enabled', ItilUtil.protoJSONStringify(true));
      }
  },

  // Cleanup
  updateModifiedElements: function(){
      jQuery(email_config.getElementQueryData(" .domain-icon.disabled")).removeClass("disabled");
      jQuery(email_config.getElementQueryData(" #profileInfo")).hide();
      jQuery(email_config.getElementQueryData(" #OtherMailbox")).html("");
  },

  updateOtherMailSettings: function(){
    jQuery(email_config.getElementQueryData(" #other")).addClass("disabled");
    jQuery(email_config.getElementQueryData(" #provider")).val("other");

    //jquery field
    jQuery(email_config.getElementQueryData(" #OtherMailbox")).html(this.other_imap_fields);
    jQuery(email_config.getElementQueryData(" #OtherMailbox")).append(this.other_smtp_fields);
    jQuery(email_config.getElementQueryData(" #imap_oauth")).val("false");
    jQuery(email_config.getElementQueryData(" #smtp_oauth")).val("false");

    if(this.mailbox_class_name === "#CustomMailbox"){
      jQuery("#email_config_submit").removeClass("disabled");
    }else{
      jQuery("#customMailUpdate, #custom-mail-update").removeClass("disabled");
    }

    jQuery("#email_config_smtp_mailbox_attributes_user_name")
    .bind("change keyup",
      function(ev){
        jQuery(email_config.getElementQueryData(" #email_config_smtp_mailbox_attributes_domain")).val(this.value.split('@')[1]);
    })
    .trigger("change")
    .blur(function(){ requireDomain(); });
  },

  handleOauth: function(url, isOnboarding){
      var is_modal_element = jQuery(".custom_mailbox_main");
      if(is_modal_element.length && is_modal_element[0].offsetParent !== null){
        this.mailbox_class_name = ".custom_mailbox_main";
      }else{
        this.mailbox_class_name = "#CustomMailbox";
      }
      if(!url.length){
          return;
      }
      email_config.updateModifiedElements();
      var enableOutgoing;
      enableOutgoing = isOnboarding ? true : jQuery(email_config.getElementQueryData(" #EnableBoth")).prop("checked");
      if(url != "other"){
          var scope = "";
          if(enableOutgoing){
              scope = "incoming_and_outgoing";
          }else{
              scope = "outgoing_only";
          }
          url = url + "&scope=" + scope + "&path=" + window.location.pathname + "&reply_email=" + jQuery(email_config.getReplyEmail()).val() + "&host=" + window.location.origin;
          email_config.updateSessionStorage();
          window.open(url, "_self");
      }else{
          email_config.updateOtherMailSettings();
          if(!enableOutgoing){
            email_config.hideIncomingMailBoxSettings();
            jQuery('#email_config_smtp_mailbox_attributes_authentication_plain').prop('checked', true);
          } else {
            jQuery('#email_config_imap_mailbox_attributes_authentication_plain, #email_config_smtp_mailbox_attributes_authentication_plain').prop('checked', true);
          }
      }
  },

  initiateOauth: function(element, isOnboarding){
      var url = "";
      switch(element.id){
          case "gmail":
              url = email_config.gmail_oauth_url;
              break;
          case "outlook":
              url = email_config.microsoft_oauth_url;
              break;
          default:
              url = "other";
              break;
      }
      email_config.handleOauth(url, isOnboarding);
  },

  setUserInputValues: function(){
    var userInputvalues = ItilUtil.sessionStorage.get("email_config_info");
    if(userInputvalues != null){
        var delete_from_server = email_config.getElementQueryData(" #email_config_imap_mailbox_attributes_delete_from_server");
        if(userInputvalues.hasOwnProperty(delete_from_server))
        {
          jQuery(delete_from_server).prop("checked", true);
          delete userInputvalues[delete_from_server];
        }
        Object.keys(userInputvalues).forEach(key => {
            jQuery(key).val(userInputvalues[key]).trigger("change");
        });
        sessionStorage.removeItem("email_config_info");
    }
  },

  setOauthMailBoxSettings: function(oauthInfo){
      // Dynamically appending Mail server settings elements
      jQuery(email_config.getElementQueryData(" #OtherMailbox")).html(this.oauth_imap_fields);
      jQuery(email_config.getElementQueryData(" #OtherMailbox")).append(this.oauth_smtp_fields);

      // Enable custom mail server and provider selection
      jQuery("#EnableMailbox").prop('checked', true).trigger("change");
      jQuery(email_config.getElementQueryData(" #" + oauthInfo["provider"])).addClass("disabled");

      if(this.mailbox_class_name === "#CustomMailbox"){
        jQuery("#email_config_submit").removeClass("disabled");
      }else{
        jQuery("#customMailUpdate, #custom-mail-update").removeClass("disabled");
      }
      
      // Updating Oauth user information
      jQuery(email_config.getElementQueryData(" #profileInfo")).css("display", "flex");
      jQuery(email_config.getElementQueryData(" #wsprofileInfo")).show();
      jQuery(email_config.getElementQueryData(" #email_config_avatar")).val(oauthInfo["avatar"]);
      jQuery(".ws_custom_main").hide();

      email_config.updateOauthConfigValues(oauthInfo);
  },

  updateOauthConfigValues: function(oauthInfo){
      // selecting scope 
      const queryString = window.location.href.fs_toQueryParams();
      var scope;
      if(queryString["scope"] === "outgoing_only"){
        jQuery(email_config.getElementQueryData(" #EnableOutgoing")).prop("checked", true);
        jQuery(email_config.getElementQueryData(" #deleteFromServer")).hide();
        email_config.hideIncomingMailBoxSettings();
        scope = ["smtp"];
      }else{
        jQuery(email_config.getElementQueryData(" #EnableBoth")).prop("checked", true);
        scope = ["imap", "smtp"];
      }
      var providerConstant;
      if(oauthInfo["provider"] == "gmail"){
        providerConstant = this.oauth_gmail_constant;
        jQuery(email_config.getElementQueryData(" .smtp_limit_alert.oauth")).css("display", "flex");
        //gmail avatar - once outlook has avatar photo access via url need to remove below code
        jQuery(email_config.getElementQueryData(" #profileInfo .avatar-text")).css("display", "none");
        var avatar = jQuery(email_config.getElementQueryData(" #avatarImage"));
        avatar.attr("src", oauthInfo["avatar"]);
        avatar.show();
        jQuery(email_config.getElementQueryData(" #profileInfo .avatar-text")).hide();
      }else{
        var isMsGraphEnabled = this.ms_graph_api_enabled && queryString["connection_type"] === 'ms-graph';
        providerConstant = isMsGraphEnabled ? this.oauth_microsoft_graph_constant : this.oauth_microsoft_constant;
        // outlook avatar - once outlook has avatar photo access via url need to remove below code
        // and handle in email_system partial 
        jQuery(email_config.getElementQueryData(" #avatarImage")).hide();
        if(oauthInfo["name"].length){
          var avatar = jQuery(email_config.getElementQueryData(" #profileInfo .avatar-text"));
          var profile_bg = 'profile-bg-' + Math.ceil(Math.random()*4);
          avatar.css("display", "inline");
          avatar.addClass(profile_bg);
          avatar.html(oauthInfo["name"][0].toUpperCase());
        }
      }

      // Updating Mail server settings value
      const email = oauthInfo["email"];
      jQuery(email_config.getElementQueryData(" #userName")).text(oauthInfo["name"]);
      jQuery(email_config.getElementQueryData(" #email_config_profile_name")).val(oauthInfo["name"]); 
      jQuery(email_config.getElementQueryData(" #userEmailId")).text(email);
      jQuery(email_config.getElementQueryData(" #supportEmailId")).text(jQuery("#reply_to_id").val());

      scope.each(function(name){
        _id = " #email_config_" + name + "_mailbox_attributes";

        jQuery(email_config.getElementQueryData(_id + '_user_name')).val(email);
        if (name == 'smtp') {
          jQuery(email_config.getElementQueryData(_id + '_server_name')).val(providerConstant[2]);
          jQuery(email_config.getElementQueryData(' #smtp_oauth')).val('true');
        } else {
          jQuery(email_config.getElementQueryData(' #imap_oauth')).val('true');
          jQuery(email_config.getElementQueryData(_id + '_server_name')).val(providerConstant[0]);
        }
        jQuery(email_config.getElementQueryData(_id + '_port')).val( (name == "imap") ? providerConstant[1] : providerConstant[3] );
      });
      jQuery('#EmailProviderLogo').find('#' + oauthInfo["provider"]).show().siblings('.ws-domain-icon').hide();

      //Updating hidden field values
      jQuery(email_config.getElementQueryData(" #provider")).val(oauthInfo["provider"]);
  },
  //Custom MailBox Enabled - Show Email Alert Template
  loadEmailErrorAlertTemplate: function (error, key, tempParams) {
    var params = tempParams;
    params['error'] = error;
    params['key'] = key;
    var template = HBSUtils.getTemplate('email_configs/custom_mailbox_error_modal')(params);
    return template;
  },
  disableMsSettingsToggle: function(){
    // Disable the toggle to select between Graph and regular OAuth 
    if(email_config.is_ms_graph_selected) {
      jQuery('#general').attr('disabled', true).parent('.radio-label').addClass('disabled');
    } else {
      jQuery('#ms-graph').attr('disabled', true).parent('.radio-label').addClass('disabled');
      jQuery('#general').attr('checked', true);
    }
    jQuery(".ms_options_disabled").removeClass('hide');
  }
});
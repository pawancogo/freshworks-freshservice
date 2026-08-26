/*jslint browser: true, devel: true */
/*global  App */

window.App = window.App || {};
window.App.Contacts.Contact_form = window.App.Contacts.Contact_form || {};

(function ($) {
  "use strict";
  window.App.Contacts.Contact_form = {

    onFirstVisit: function (data) {
      this.onVisit(data);
    },
    onVisit: function (data) {
      this.bindGroupValidation();
      // this.bindAutocomplete();
      // this.bindCompanySelect2();
      this.bindHandlers();
      this.manageNewEmail();
      this.primaryUserEmail = $('#user_email');
    },

    bindGroupValidation: function() {
      if(!jQuery(".form_wrapper").hasClass('freshid-account')) {
        $('#user_phone, #user_mobile, #user_email').addClass('fillone');      
      }
    },

    bindAutocomplete: function () {
      $("#user_company_name").autocomplete({
        source: function (request, response) {
            $.ajax({
                url: "/search/autocomplete/companies",
                data: {
                    q: request.term
                },
                success: function (data) {
                    response($.map(data.results,
                    function(item) {
                        return {
                            label: escapeHtml(item.value),
                            value: item.value
                        }
                    }));
                }
            });
        },
          select: function (event, ui) {
                $("#user_address").focus();
              },
          open: function () {
              $(this).removeClass('ui-corner-all');
          }
        }).data("autocomplete")._renderItem = function (ul, item) {
            return $("<li></li>")
            .data("item.autocomplete", item)
            .append("<a>" + item.label + "</a>")
            .appendTo(ul);
          };
    },

    bindCompanySelect2: function () {
      $("input[name='user[tag_names]']").select2({
        tags: window.App.Contacts.Contact_form.tags_options.split(","),
        tokenSeparators: [',']
      });
    },

    bindHandlers: function () {
      this.bindContactSubmitClick();
      this.bindCustomerKeyup();
      this.bindMenuItemClick();
      this.bindAddNewMailClick();
      this.bindPrimaryMakerClick();
      this.bindRemoveImageClick();
      this.bindCancelEmailClick();
      this.toggleAddNewEmail();
      this.enableClientManager();
    },

    bindContactSubmitClick: function () {
      $('body').on('click.contact_form', '#contact_submit', function(ev){
        if($.trim($('#user_company_name').val()) == '') {
          $('#user_client_manager').removeAttr('checked');
        }
      });
    },

    bindCustomerKeyup: function () {
      $("body").on('keyup.contact_form', '#user_company_name', function(ev) {
        var company = this.value.trim();
        if (company != "") {
            $('#user_client_manager').removeAttr("disabled");
        }
        else
        {
          $('#user_client_manager').removeAttr('checked');
          $('#user_client_manager').prop("disabled", true);
        }
      });
    },

    bindMenuItemClick: function () {
      $('body').on('click.contact_form', ".ui-menu-item", function(ev){
        $("#user_address").focus();
      });
    },

    bindAddNewMailClick: function () {
      var self = this;
      $('body').on('click.contact_form', '#add_new_mail', function(ev){
        self.addEmailClick(this);
      });
    },

    addEmailClick: function (obj) {
      if(!$(obj).hasClass('disabled')) {
        if(this.emailWithNoErrors()) {
          this.renderNewEmail();
          $('#emails_con').find('input[type="text"]').last().focus();
        }
        this.manageNewEmail();
      }
    },

    renderNewEmail: function(userEmail="") {
      var email= $('#emails_con ul li:last').length > 0 ? $('#emails_con ul li:last').data("count")+1 : 1;
      var att_name="user[user_emails_attributes]["+email+"]";
      var isFreshIdV2Enabled=jQuery(".form_wrapper").hasClass('freshid-account');
      $(JST["app/contacts/add_email"]({"email" : email, "user_email": userEmail, "att_name" : att_name, "isFreshIdV2Enabled": isFreshIdV2Enabled, "set_fid_initial_fields" : false})).appendTo('ul.user_emails');
    },

    bindPrimaryMakerClick: function () {
      var self = this, $secondaryEmailEle;
      $('body').on('click.contact_form', '.email-tick.make_primary', function(){
        var primaryEmail = $('ul.user_emails li.disabled').first();
        var secondaryEmail = $(this).parent();
        self.buildUEObject(primaryEmail, 0, false, {"count": primaryEmail.data('count'),"email_id": primaryEmail.data('id'), "value": primaryEmail.data('email')});
        self.buildUEObject(secondaryEmail, 1, false, {"count": secondaryEmail.data('count'),"email_id": secondaryEmail.data('id'), "value": secondaryEmail.data('email')});
      });
      $('body').on('click.contact_form', 'a.set-primary-mail', function(){
        $secondaryEmailEle = $(this);
        if($('#requester_form').hasClass('fid-update-in-fs')) {
          $('#set-user-email-primary').click();
        } else {
          self.swapSecondaryEmailAsPrimary($secondaryEmailEle);
        }
      });
      $('body').on('click.contact_form', '#set-primary-email-modal-submit', function() {
        self.primaryUserEmail.addClass('secondary-email-swapped');
        self.swapSecondaryEmailAsPrimary($secondaryEmailEle);
        $(document).scrollTop(0);
        $('#set-primary-email-modal').modal('hide');
      });
    },

    swapSecondaryEmailAsPrimary: function($secondaryEmailEle) {
      var $primaryEmailParentEle = this.primaryUserEmail.closest('li');
      var primaryEmail = this.primaryUserEmail.val();
      var primaryEmailDataId = $primaryEmailParentEle.attr('data-id');
      var secondaryUserEmailData = $secondaryEmailEle.closest('li').data();
      this.buildUEObject($secondaryEmailEle.parent(),0, true, {"count": secondaryUserEmailData.count,"email_id": primaryEmailDataId, "value": primaryEmail});
      if($('#emails_con ul').hasClass('freshid-emails')) {
        this.primaryUserEmail.val(secondaryUserEmailData.email);
        $primaryEmailParentEle.attr('data-id', secondaryUserEmailData.id);
        $primaryEmailParentEle.children('.ue_id').val(secondaryUserEmailData.id);
        this.primaryUserEmail.focus().trigger('change', 'PROGMATIC_CHANGE');
      }
    },

    primaryDisabled: function(primary) {
      if(primary)
        return "disabled"
      else
        return ""
    },

    buildUEObject: function (obj, primary, isFreshIdV2Enabled, emailData) {
      var liPosition = isFreshIdV2Enabled ? emailData.count - 1 : emailData.count;
      $(JST["app/contacts/email_template"]({"number" : emailData.count, "value" : emailData.value, "email_id" : emailData.email_id, "primary" : primary, "disabledclass" : this.primaryDisabled(primary), "freshIdEnabled": isFreshIdV2Enabled})).insertAfter(".user_emails li:eq("+liPosition+")");
      obj.remove();
    },
    bindRemoveImageClick: function () {
      var self = this;
      $('body').on('click.contact_form', '.ue_remove_image', function(){
        if(!$(this).hasClass('disabled')){
          if(confirm(window.App.Contacts.Contact_form.confirm_text))
          {
            $(this).siblings("input[type=hidden].ue_destroy").val(1);
            $(this).parent().addClass('destroyed').hide();
            if($('#emails_con').find('input.useremail').length==0)
            {
              self.addEmailClick(this);
            }
          }
        }
        self.manageNewEmail();
      });
    },

    bindCancelEmailClick: function () {
      var self = this;
      $("body").on('click.contact_form', '.ue_cancel_email', function(ev){
        $(this).parent().remove();
        if(!$('ue_cancel_email').length)
          $('#add_new_mail').removeClass('disabled')
        self.manageNewEmail();
      });
    },

    toggleAddNewEmail: function () {
      var self = this;
      $('body').on('keyup.contact_form focusout.contact_form', '.useremail', function(){
        self.manageNewEmail();
      });
    },

    manageNewEmail: function () {
      var count = $('#emails_con ul').hasClass('freshid-emails') ? 4 : 5;
      if( this.emailWithNoErrors() && $('#emails_con li').not('.destroyed').length<count){
          $('#add_new_mail').removeClass('disabled')
        }else{
          $('#add_new_mail').addClass('disabled')
        }

        if($('#emails_con li').not('.destroyed').length >= count){
          $('.ue_add_email').hide();
        }else{
          $('.ue_add_email').show();
        }
        
        if($('#emails_con ul').hasClass('freshid-emails') && $('#emails_con li').not('.destroyed').length === 0) {
          this.renderNewEmail();
          $('#add_new_mail').addClass('disabled');
        }
    },

    emailWithNoErrors: function () {
      return (!$('.useremail.email-error').length && $('input.useremail').last().val())
    },

    enableClientManager: function () {
      $('#user_company_name').trigger('keyup');
    },

    onLeave: function (data) {
      $('body').off('.contact_form');
    }
  };
}(window.jQuery));

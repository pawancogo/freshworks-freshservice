function passwordReset(ctx) {

  var passwordPolicyList = [];

  this.init = function() {
    setPageName(ctx);
    this.createPasswordPolicyList();
    this.render();
  }

  this.render = function() {
    $(PAGE_MAIN).html(PAGES_TEMPLATES.password_reset({token: ctx.params.token, passwordPolicy: passwordPolicyList}));
    this.afterRender();
  }

  this.afterRender = function() {
    $('#new_password').focus();
    this.setValidators();
    if(passwordPolicyList.length === 0){
      $('#password-policy-list').addClass('hide-policy');
    }
    $('#password-reset-form').validate({
      invalidHandler: function(event, validator) {
        var errors = validator.numberOfInvalids();
        if(errors === 2) {
          $('#new_password').focus();
        } else {
          $(this).find("input.error").focus();
        }
      }
    });
    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: ctx,
        page: PAGE_NAME[ctx.routePath]
      }
    });
  }
  
  this.setValidators = function() {
    $.validator.addMethod("password_confirmation", function(value, element){
      return ($(element).val() == $("#new_password").val());
    }, I18n.t('portal.validator.password_do_not_match'))
  }

  this.createPasswordPolicyList = function() {
    if(typeof PASSWORD_POLICY !== 'undefined') {
      var passwordPolicy = PASSWORD_POLICY.password_policy;
      passwordPolicy.policies.forEach(function(policy) {
        switch(policy) {
          case "minimum_characters":
          case "cannot_be_same_as_past_passwords":
            passwordPolicyList.push(I18n.t('portal.password_policy_popover.' + policy, {count: passwordPolicy.configs[policy]}))
            break;
          case "cannot_contain_user_name":
          case "atleast_an_alphabet_and_number":
          case "have_mixed_case":
          case "have_special_character":
            passwordPolicyList.push(I18n.t('portal.password_policy_popover.' + policy));
            break;
        }
      });
    }
  }
  
  this.init();
}
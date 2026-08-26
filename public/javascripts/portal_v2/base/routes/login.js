/**
 * Handles Login Functionality.
 * Validates Login Form and show Authentication Errors if they are present.
 * @param {Object} context 
 */
function Login(context) {
  setPageName(context);
  $(PAGE_MAIN).html(
    PAGES_TEMPLATES.login({
      fresh_url: PORTAL.fresh_id,
      fresh_id: FEATURES.freshid,
      google_sso: FEATURES.google_sso,
      siteKey: LOGIN.siteKey,
      serverUrl: RECAPTCHA_CONST.serverUrl
    })
  );
  this.ctx = context;
  this.init();
}

Login.prototype = {
  /**
   * Initializes the necessary funtions required for Login Page.
   */
  init: function() {
    $('#user_email').focus();
    this.afterRendering();
  },

  /**
   * Once the DOM is loaded, set of functions includes Form Validation intialization, 
   * attaching events to the DOM elements are executed.
   */
  afterRendering: function() {
    $('#login-area').validate(LOGIN_FORM_VALIDATION);
    $('#forgot-area').validate(FORGOT_FORM_VALIDATION);
    this.attachEvents();
  },

  /**
   * Attaching all events required after DOM got loaded.
   */
  attachEvents: function() {
    $('.toggle-forgot-form, .mobile-toggle-forgot-form').click(function(event) {
      $('#forgot-form, #login-form').toggle();
      $('#forgot-form .forgot-header, #user_email').focus();
      event.preventDefault();
    });
    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: this.ctx,
        page: PAGE_NAME[this.ctx.routePath]
      }
    });
  }
}

/**
 * 
 * @param {Object} ctx
 * Callback function gets executed when user hits login url. 
 */
function login(ctx) {
  if(FEATURES.fresh_id_v2 || PORTAL.sso_enabled) {
    window.location.href = '/support/login';
  }
  else {
    new Login(ctx);
  }
}
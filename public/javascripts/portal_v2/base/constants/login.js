
// For Login Form Validation in Login Page
var LOGIN_FORM_VALIDATION = {
  rules: {
    'user_session[email]': {
        required: true,
        email: true
    },
    'user_session[password]': {
        required: true,
    }
  },
  messages: {
    'user_session[email]': {
      required: I18n.t('portal.requester.email_error'),
      email: I18n.t('portal.requester.email_error')
    },
    'user_session[password]': {
      required: I18n.t('portal.requester.password_error')
    }
  }
};

var FORGOT_FORM_VALIDATION = {
  rules: {
    'email': {
      required: true,
      email: true
    }
  },
  messages: {
    'email': {
      required: I18n.t('portal.requester.email_error'),
      email: I18n.t('portal.requester.email_error')
    }
  }
};
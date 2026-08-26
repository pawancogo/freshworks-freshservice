import Service from '@ember/service';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';

export default class ExceptionHandlerService extends Service {
  @service flashMessages;
  @service intl;

  handleException(exception, fallbackLocaleKey = 'fs.errors.something_went_wrong') {
    const errors = exception?.errors || [];
    if (errors?.length) {
      const errorMsg = errors[0]?.message;

      if (errorMsg) {
        this.flashMessages.danger(htmlSafe(errorMsg));
      } else if (errors[0].status === '500') {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
      } else if (errors[0].status === '403') {
        this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
      }
    } else {
      this.flashMessages.danger(exception.message || this.intl.t(fallbackLocaleKey));
    }
  }
}

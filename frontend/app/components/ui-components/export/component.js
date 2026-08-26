/**
 * Component for export functionality
 * @todo 'Add option to pass a modal before initiating export'
 * @example '<UiComponents::export data-test-id="app-export" class="sam-export"
              @url			=	"/sam/export_csv"
              @payload		=	{{exportPayload}}
              @successMessage = 	{{t "fs.applications.list.app_export_success"}}
            />'
 * @param url [String] - mandatory
 * @param label [String]
 * @param successMessage [String]
 * @param errorMessage [String]
 * @param payloadd [Object]
 */
import Component from '@ember/component';
import { computed } from '@ember/object';
import { inject as service } from '@ember/service';

export default Component.extend({

  fetch: service(),

  // Label for the export button
  label: computed(function() {
    return this.intl.t('fs.common.export');
  }),

  successMessage: computed(function() {
    return this.intl.t('fs.common.export_success');
  }),

  errorMessage: computed(function() {
    return this.intl.t('fs.errors.something_went_wrong');
  }),

  didInsertElement() {
    if(window.keyboardUser)
      this.element.firstElementChild.focus();
  },

  actions: {
    // Method that initiates the export
    initiateExport(e) {

      let options = {
        method: 'post',
        body: this.payload
      };
      e.target.blur();
      this.fetch.request(this.url, options)
        .then(() => {
          this.flashMessages.success(this.successMessage);
        }).catch(() => {
          this.flashMessages.danger(this.errorMessage);
        });
    }
  }
});

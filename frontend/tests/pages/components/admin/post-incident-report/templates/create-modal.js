import { collection, create, triggerable } from 'ember-cli-page-object';

export default create({
  scope: '.create-template-modal',
  header: {
    scope: '.ember-modal-header',
    closeBtn: {
      scope: '.ember-modal-close',
    },
    title: {
      scope: '.title',
    },
  },
  body: {
    scope: '.ember-modal-body',
    form: {
      scope: '.create-template form',
      templateTitle: {
        scope: '[formserv-field-name="title"]',
        input: {
          scope: 'input'
        },
        error: {
          scope: '.form-field--errors'
        }
      },
      uploadTemplateOption: {
        scope: '.upload-template input'
      },
      createFromScratchOption: {
        scope: '.create-from-scratch input'
      },
      alertBanner: {
        scope: '.fs-alert'
      },
      attachFileContainer: {
        scope: '.attach-files',
        trigger: triggerable('change', '#attach_file'),
        error: {
          scope: '.field-required-error'
        },
        list: {
          scope: '.attachment-list',
          items: collection('.list-file-item', {
            name: {
              scope: '.file-info .file'
            },
            deleteFile: {
              scope: '.delete-file'
            }
          })
        }
      }
    }
  },
  footer: {
    scope: '.ember-modal-footer',
    continue: {
      scope: '[data-test-id="modal-submit"]'
    },
    cancel: {
      scope: '[data-test-id="modal-cancel"]'
    }
  }
});

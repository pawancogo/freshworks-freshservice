var ModalDialogHelper = function () {};
(function ($) {
	'use strict';
    ModalDialogHelper = function(modalOptions) {
            this.selectors = {
                modal: '#' + modalOptions.modalId,
                cancelButton: '#' + modalOptions.modalId + '_cancel',
                confirmButton: '#' + modalOptions.modalId + '_confirm',
                backdrop: '.modal-backdrop'
            }

            this.destroy();
            this.init(modalOptions);
            this.attachEvents(modalOptions);
        }
    ModalDialogHelper.prototype = {
        init(modalOptions) {
            var modalTemplateOptions = {
                modal_id: modalOptions.modalId,
                modal_title: modalOptions.title,
                classes: modalOptions.styleClass || 'modal-dialog-helper-wrapper',
                showBackdrop: false,
                cancel_button_class: 'btn',
                submit_button_class: 'btn btn-primary',
                cancel_button_id: modalOptions.modalId + '_cancel',
                submit_button_id: modalOptions.modalId + '_confirm',
                cancel_text: I18n.t('js_translations.cancel'),
                submit_text: modalOptions.submitLabel || I18n.t('js_translations.confirm'),
                modal_body_content: modalOptions.modalBodyContent,
                submit_url: 'javascript:void(0);'
            }
            var modalTemplate = HBSUtils.getTemplate('components/hbs_modal');

            $(modalOptions.appendToSelector || 'body').append(modalTemplate(modalTemplateOptions));
            // Add tabindex
            $(this.selectors.modal).attr('tabindex', '-1');
        },

        attachEvents(modalOptions) {
            var self = this;

            $(this.selectors.cancelButton).off('click').on('click', function() {
                modalOptions.onCancel && modalOptions.onCancel(self);
            });

            $(this.selectors.confirmButton).off('click').on('click', function() {
                modalOptions.onConfirm && modalOptions.onConfirm(self);
            });
        },

        toggleVisibility(show) {
            $(this.selectors.modal).toggleClass('hide', !show);
            $(this.selectors.modal).addClass(show ? 'in': 'out');
            if(!show) {
                $(this.selectors.backdrop).remove();
            } else {
                $('body').append('<div class="modal-backdrop"> </div>');
                // Focus modal for accessibility when opening (with slight delay for animations)
                setTimeout(() => {
                    $(this.selectors.modal).focus();
                }, 100);
            }
        },

        setConfirmButtonDisableState(isDisable) {
            $(this.selectors.confirmButton).prop('disabled', isDisable);
        },

        destroy() {
            $(this.selectors.modal).remove();
        }
    }
}(window.jQuery));
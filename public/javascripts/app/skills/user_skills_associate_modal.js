var UserSkillsAssociateModal = function() { };
(function($) {
    'use strict';
    UserSkillsAssociateModal = function(opts) {
            this.iframeManager;
            this.agentId = opts.agentId;
            this.isRerender = false;
            this.loadingContainer;
            this.constant = {
                URL: window.location.origin + '/a/agents/' + opts.agentId + '/skills/associate?iframe=true',
                eventChannel: 'userSkillsAssociate',
                eventActions: {
                    HANDLE_TOAST_MESSAGE: 'toaster-msg',
                    CLOSE: 'close'
                },
                postEvents: {
                    UPDATED: 'updated'
                }
            };
            this.iframeContainer = $('body');
        }

        UserSkillsAssociateModal.prototype = {
            init(cb) {
                this.createLoaderElement();
                if(this.iframeManager) {
                    cb();
                } else {
                    this.loadingContainer.removeClass('hide');
                    this.initializeIframe();
                    this.iframeManager.iframe.on('load', this.onIFrameLoad.bind(this, cb));
                }
            },

            initializeIframe() {
                this.iframeManager = new IframeManager({
                    iframeId: 'ember-user-skills-associate',
                    iframeClass: 'fservice-app-in-iframe',
                    appendToCont: this.iframeContainer,
                    url: this.constant.URL,
                    eagerLoad: true,
                    eventChannel: this.constant.eventChannel,
                    eventActions: {
                        [this.constant.eventActions.HANDLE_TOAST_MESSAGE]: this.onHandleToastMessage.bind(this),
                        [this.constant.eventActions.CLOSE]: this.onCloseModal.bind(this)
                    }
				});
            },

            onIFrameLoad(onLoadCB) {
               onLoadCB();
               this.loadingContainer.addClass('hide');
            },

            createLoaderElement() {
                if($('#user-skills-new-loader-container').length === 0) {
                    var loaderElement = $('<div id="user-skills-new-loader-container"><div class="sloading loading-small loading-block"></div></div>');
                    $('body').append(loaderElement);
                }
                this.loadingContainer = $('#user-skills-new-loader-container');
            },

            toggleDisplay(isShow) {
                this.iframeManager.toggleIframe(isShow);
                this.iframeManager.triggerIframeEvent(this.constant.postEvents.UPDATED, {
                    updateActionType: 'PAGE_TOGGLE',
                    data: {
                        isShow
                    }
                });
            },

            onCloseModal(data) {
                this.toggleDisplay(false);
                if(data.actionType === 'SKILLS_SAVED_SUCCESS') {
                    window.userSkillListPage.onSkillsAssociatedSaved();
                }

                if(data.actionType === 'REDIRECT_ON_ERROR') {
                    this.onHandleToastMessage({
                        type: 'error',
                        message: data.message
                    });

                    window.location.href = data.redirectUrl;
                }
            },

            onHandleToastMessage(data) {
                var type = data.type === 'danger' ? 'error' : data.type;

                toastr[type](data.message);
            }
        }
}(window.jQuery));
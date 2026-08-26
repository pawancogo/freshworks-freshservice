window.WfValidatorUtils = (function() {
    'use strict';

    const handleNodeOperations = (event) => {
        if(event === "Node Deletion") {
            jQuery("#workflow-delete-close").addClass("disabled");
        }
        WF_UTILS.outOfSync(I18n.t('js_translations.workflow_apps.invalid_workflow'), true);
    };

    const handleSubmitButtonState = (node) => {
        if(window.gridValidator && window.gridValidator.hasDuplicateNodes === true) {
            if(node && node.attr('data-new') == 'true' && jQuery('#workflow-modal').data().modal.isShown) {
                jQuery("#workflow-submit").addClass("disabled");
            }
        } 
    }

    return {
        handleNodeOperations,
        handleSubmitButtonState
    };
})(); 
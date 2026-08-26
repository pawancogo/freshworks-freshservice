/**
 * wfSubflow - Subflow Feature Instance
 * Self-contained feature management with wf prefix
 */

window.wfSubflow = (function() {
    'use strict';

    const init = (options) => {
        const { mode, filter, editor } = options;

        if (mode === 'grid') {
            editor.wfSubflowGrid = new wfSubflowGrid(editor);
            filter.wfSubflowConfig = new wfSubflowConfig(editor, filter);
        } else if (mode === 'node') {
            filter.wfSubflowNode = new wfSubflowNode(editor, filter);
        }
    };

    return {
        init
    };
})(); 
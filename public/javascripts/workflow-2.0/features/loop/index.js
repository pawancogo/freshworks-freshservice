/**
 * wfLoop - Loop Feature Instance
 * Self-contained feature management with wf prefix
 */

window.wfLoop = (function() {
    'use strict';

    const init = (options) => {
        const { filter, editor } = options;
        filter.wfLoopConfig = new wfLoopConfig(editor, filter);
    };

    return {
        init
    };
})(); 
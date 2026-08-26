window.WorkflowUtils = (function() {
    'use strict';

    const defineProtectedProperty = function(obj, name, value) {
        Object.defineProperty(obj, name, {
            value: value,
            enumerable: false,
            writable: true
        });
    };

    function isMalicious(input) {
        if (input == null || typeof input !== 'string') {
            return true;
        }
        var decodedInput = WF_UTILS.decodeHTMLEntities(input);
        return window.WORKFLOW.HAS_MALICIOUS_HTML_REGEX.test(decodedInput);
    }

    function hasMaliciousKeys(obj) {
        if (obj === null || typeof obj !== 'object') {
            return false;
        }
        var isMaliciousKey = false;
        for (var key in obj) {
            if (isMalicious(key) || hasMaliciousKeys(obj[key])) {
                isMaliciousKey = true;
                break;
            }
        }
        return isMaliciousKey;
    }

    return {
        defineProtectedProperty,
        isMalicious,
        hasMaliciousKeys
    };
})();
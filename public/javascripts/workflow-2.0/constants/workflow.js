window.WORKFLOW = {
    HAS_MALICIOUS_HTML_REGEX: /<\/?[a-zA-Z][^>]*>/,
    BASIC_NODES: {
        event: ['EVENT', 'CONDITION', 'ACTION'],
        schedule: ['SCHEDULE', 'CONDITION', 'ACTION'],
        subflow: ['CONDITION', 'ACTION']
    },
    MODULES: {
        TICKET: "ticket",
        PROBLEM: "problem",
        CHANGE: "change",
        RELEASE: "release",
        TASK: "task",
        ASSET: "asset",
        APPLICATION_USER: "application_user",//sw user
        ALERT: "alert"
    },
    TYPES: {
        EVENT: "event",
        SCHEDULE: "schedule",
        SUBFLOW: "subflow"
    },
    NODE_TYPES: {
        EVENT: "EVENT",
        SCHEDULE: "SCHEDULE",
        CONDITION: "CONDITION",
        ACTION: "ACTION",
        APPROVAL: "APPROVAL",
        PARSER: "PARSER",
        READER: "READER",
        ORCHESTRATION: "ORCHESTRATION",
        WEBREQUEST: "WEBREQUEST",
        EXPRESSION: "EXPRESSION",
        TIMER: "TIMER"
    }
}; 
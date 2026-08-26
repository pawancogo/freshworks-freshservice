const PHONE_CALL_TYPES = {
    "abandoned": {
        "label": "abandoned",
        "connecting_term": "to"
    },
    "completed": {
        "label": "conversation_between",
        "connecting_term": "and"
    },
    "voicemail": {
        "label": "voicemail",
        "connecting_term": "to"
    },
    "voicemail_inprogress": {
        "label": "voicemail",
        "connecting_term": "to"
    },
    "default": {
        "label": "conversation_between",
        "connecting_term": "and"
    }
}

const ABANDONED_CALL_TYPE = 'abandoned';

export {
    PHONE_CALL_TYPES,
    ABANDONED_CALL_TYPE
}
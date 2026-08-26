const contractActionIdentifierLiteral = function(action) {
    const identifierLiteral = {
        "active_delegatee": (content) => {
            this.type = content.type;
            this.translationKey.push("active_delegatee");
            this.delegatorName = content.delegator_name;
        },
        "active": (content) => {
            this.translationKey.push("active");
            this.type = content.type;
        },
        "approved_delegatee": (content) => {
            this.translationKey.push("approved_delegatee");
            this.type = content.type;
            this.delegatorName = content.delegator_name;
        },
        "approved_extension": () => {
            this.translationKey.push("approved_extension");
        },
        "approved_renewal": () => {
            this.translationKey.push("approved_renewal");
        },
        "approved": (content) => {
            this.translationKey.push("approved");
            this.type = content.type;
        },
        "cancelled": (content) => {
            this.translationKey.push("cancelled");
            this.type = content.type;
        },
        "custom_status1": () => {
            this.translationKey.push("custom_status.custom_status1");
        },
        "custom_status3": () => {
            this.translationKey.push("custom_status.custom_status3");
        },
        "custom_status4": () => {
            this.translationKey.push("custom_status.custom_status4");
        },
        "custom_status5": () => {
            this.translationKey.push("custom_status.custom_status5");
        },
        "decline_esign": () => {
            this.translationKey.push("decline_esign");
        },
        "deleted": (content) => {
            this.translationKey.push("deleted");
            this.name = `'${content.name}'`;
        },
        "draft": () => {
            this.translationKey.push("draft");
        },
        "esigned": () => {
            this.translationKey.push("esigned");
        },
        "expired_extension": () => {
            this.translationKey.push("expired_extension");
        },
        "expired_new_item": () => {
            this.translationKey.push("expired_new_item");
        },
        "expired_renewal": () => {
            this.translationKey.push("expired_renewal");
        },
        "expired": (content) => {
            this.translationKey.push("expired");
            this.type = content.type;
        },
        "extension": () => {
            this.translationKey.push("extension");
        },
        "new_item": () => {
            this.translationKey.push("new_item");
        },
        "pending_esign": () => {
            this.translationKey.push("pending_esign");
        },
        "pending": () => {
            this.translationKey.push("pending");
        },
        "rejected_delegatee": (content) => {
            this.translationKey.push("rejected_delegatee");
            this.type = content.type;
            this.delegatorName = content.delegator_name;
        },
        "rejected": (content) => {
            this.translationKey.push("rejected");
            this.type = content.type;
        },
        "renewal": () => {
            this.translationKey.push("renewal");
        },
        "status_changed": (content) => {
            this.translationKey.push("status_changed");
            this.type = content.type;
            this.status = content.status;
        },
        "status_esign": (content) => {
            this.translationKey.push("status_changed");
            this.name = content.name;
            this.status = content.status;
        }
    }
    try {
        return identifierLiteral[action.type](action.content);
    } catch (error) {
        this.isError = true;
        this.onErrorParsing(error);
    }
}

export default contractActionIdentifierLiteral;

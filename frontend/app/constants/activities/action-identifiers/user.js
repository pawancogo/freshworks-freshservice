const userActionIdentifierLiteral = function(actionType) {
    const identifierLiteral = {
        "user_forget": () => {
            this.translationKey.push("forget");
        },
        "user_analytics_in": () => {
            this.translationKey.push("analytics_opt_in");
        },
        "user_analytics_out": () => {
            this.translationKey.push("analytics_opt_out");
        }
    }
    try {
        return identifierLiteral[actionType]();
    } catch (error) {
        this.isError = true;
        this.onErrorParsing(error);
    }
}

export default userActionIdentifierLiteral;

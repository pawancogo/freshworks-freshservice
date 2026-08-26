const ticketConvoActionIdentifierLiteral = function(note, generateUrlCallback) {
    const identifierLiteral = {
        "email": () => {
            if(note.incoming) {
                this.translationKey.push("in_email");
                this.convoPath = generateUrlCallback('email response');
            }
            else {
                if(note.private) {
                    this.translationKey.push("out_email_private");
                    this.convoPath = generateUrlCallback('forwarded');
                }
                else {
                    this.translationKey.push("out_email");
                    this.convoPath = generateUrlCallback('reply');
                }
            }
        },
        "forward": () => {
            this.translationKey.push("out_email_private_note_fwd");
             this.convoPath = generateUrlCallback('forwarded');
        },
        "reply": () => {
            this.translationKey.push("out_email_private_note_reply");
              this.convoPath = generateUrlCallback('reply');
        },
        "feedback": () => {
            this.translationKey.push("cssurvey");
            this.convoPath = generateUrlCallback('Customer Satisfaction Survey');
        },
        "default": () => {
            this.translationKey.push("note");
            this.convoPath = generateUrlCallback('note');
        }
    };
    try {
        (identifierLiteral[note.source]||identifierLiteral['default'])();
    } catch (error) {
        this.error = true;
        this.onErrorParsing(error);
    }
}

export default ticketConvoActionIdentifierLiteral;

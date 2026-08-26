// Below logic assumes the existence of a global variable `kbaseData`
// which is an object containing key-value pairs for Kbase entries.

/**
 * sample kbaseData object
 {
    "email_configs": {
        "url": "https://support.freshservice.com/a/solutions/articles/email-mailboxes",
        "sections": {
            "custom_mailbox": {
                "gmail": {
                    "url": "https://support.freshservice.com/a/solutions/articles/custom-mailbox-gmail",
                    "msp_url": "https://msp.support.freshservice.com/a/solutions/articles/custom-mailbox-gmail"
                }
            }
        }
    }
}
 */

/**
 * Usage
 *  Kbase.fetchLink('email_configs') ==> "https://support.freshservice.com/a/solutions/articles/email-mailboxes"
 *  Kbase.fetchLink('email_configs', ['sections', 'custom_mailbox', 'gmail']) ==> (ITSM) "https://support.freshservice.com/a/solutions/articles/custom-mailbox-gmail"
 *  Kbase.fetchLink('email_configs', ['sections', 'custom_mailbox', 'gmail']) ==> (MSP) "https://msp.support.freshservice.com/a/solutions/articles/custom-mailbox-gmail"
 */

(function() {
    const Kbase = {
      fetchMeta: (key, modifiers = []) => {
        let entry = window.kbaseData[key];
        if (!entry) {
          throw new Error(`Kbase entry not found for key: ${key}`);
        }
  
        for (const modifier of modifiers) {
          entry = entry[modifier];
          if (!entry) {
            throw new Error(`Kbase entry not found for key: ${key} with modifiers: ${modifiers}`);
          }
        }
  
        return entry;
      },
  
      fetchLink: (key, modifiers = []) => {
        const entry = Kbase.fetchMeta(key, modifiers);
        const mode = window.account_attributes.mode;
        const urlKey = mode ? `${mode}_url` : 'url';
        return entry[urlKey] || entry['url'];
      },
    };
  
    window.Kbase = Kbase;
  })();

function _defineProperty(obj, key, value) { if (key in obj) { Object.defineProperty(obj, key, { value: value, enumerable: true, configurable: true, writable: true }); } else { obj[key] = value; } return obj; }

var DataAPI = ProtoClass.create({
    initialize: function() {
        this.Nodes = {
            contact: new ContactApiNode(),
            asset: new AssetApiNode()
        };
        this.validAttrs = [ 'loggedInUser', 'domainName', 'hostName' ];
    },

    get: function(attribute) {
        var global_attributes = {
            loggedInUser: current_user.agent,
            domainName: window.current_account_full_domain.domainName,
            hostName: window.current_account_full_domain.hostName
        };

        if (global_attributes.hasOwnProperty(attribute)) {
            return _defineProperty({}, attribute, global_attributes[attribute]);
        }

        if (!this.Nodes.hasOwnProperty(page_type)) {
            return { error: 'Unsupported Page' };
        }

        return this.Nodes[page_type].get(attribute);
    }
});
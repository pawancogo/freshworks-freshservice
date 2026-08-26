function _defineProperty(obj, key, value) { if (key in obj) { Object.defineProperty(obj, key, { value: value, enumerable: true, configurable: true, writable: true }); } else { obj[key] = value; } return obj; }

var ContactApiNode = ProtoClass.create({
    initialize: function() {
        this.validAttrs = ['requester', 'department'];
    },

    get: function(attribute) {
        var data_map = {
                "requester": requester.user,
                "department": departments.departments
            },
            data;
        if (this.validAttrs.indexOf(attribute) == -1) return { error: 'Invalid attribute provided' };
        data = data_map[attribute];
        return _defineProperty({}, attribute, data);
    }
});
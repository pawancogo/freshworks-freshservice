function _defineProperty(obj, key, value) { if (key in obj) { Object.defineProperty(obj, key, { value: value, enumerable: true, configurable: true, writable: true }); } else { obj[key] = value; } return obj; }

  var AssetApiNode = ProtoClass.create({
     initialize: function() {
         this.validAttrs = ['asset'];
     },

      get: function(attribute) {
         var data_map = {
                 "asset": dom_helper_data.config_item
             },
             data;
         if (this.validAttrs.indexOf(attribute) == -1) return { error: 'Invalid attribute provided' };
         data = data_map[attribute] || {};
         return _defineProperty({}, attribute, data);
     }
 }); 
/**
 * Copy from nestedtree without using prototype.js dependencies
 * @author venom
 * Tree hash that is used in the Ticket form customizer
 * The object can parse two type of data 
 * First a string intended with tabs 
 *  _category = no tabs
 *      _subcategory = one tab
 *          _item = two tabs
 * Second an two dimensional array in the following format
 * [[ category, 0, 
 *      [subcategory, 0, 
 *          [item, 0]]]]        
 
 * The data set can return the obj in the folloing ways
 * 1. The same array format
 * 2. The same string format
 * 3. A set of select options for each category, subcategory or item
 */ 

var $t = function(id, display_id){
  this.id = id || "0";
  this.display_id = display_id || "0";
  this.children = new $H();
}

$t.prototype = {
  set: function(key, child){
    this.children.set(key, child);
  },
  get: function(key){
    return (key != "...") ? this.children.get(key) : "";
  }
}

var NestedField = function(data) {                  
  this._blank = "...";
  this.tree = new $H();
  this.readData(data);
}

NestedField.prototype = {
  readData: function(data){   
    delete this.tree;
    this.tree = new $H();
    this.third_level = this.second_level = false;
    if(typeof data == "string")
      this.parseString(data);
    else if(typeof data == "object")
      this.parseObject(data); 
  },
  removeTests: function(text){
    return text.replace(/[\t\r]/g, '').fs_strip();
  },
  testChar: function(text){
    return /[\t\r]/g.test(text);
  },
  parseObject: function(_obj){
  _self = this; 
  _obj.forEach(function(_category){
    _self.tree.set(_category[0], new $t(_category[1], _category[3]));
    if(!_category[2]) return;
        _category[2].forEach(function(_subcategory){
         _self.tree.get(_category[0]).set(_subcategory[0], new $t(_subcategory[1], _subcategory[3]));
         _self.setSecondPresent();
         if(!_subcategory[2]) return;
          _subcategory[2].forEach(function(_item){
              _self.tree.get(_category[0]).get(_subcategory[0]).set(_item[0], new $t(_item[1], _item[2]));
              _self.setThirdPresent();
          });
      });
  });
  },        
  parseString: function(_text){
  _self = this,
  _category = "",
  _subcategory = "",
  _item = "",
  _caseoption = "";
    _text.split("\n")
        .forEach(function(_item){
           try{                    
               _caseoption = (_self.testChar(_item[0])) ? ((_self.testChar(_item[1])) ? 2 : 1): 0;
               _item = _self.removeTests(_item);        
               if(_item == '') return;
               switch(_caseoption){
                  case 0:
                     _self.tree.set(_item, new $t());
                     _category = _item;
                  break;
                  case 1:   
                    _self.tree.get(_category).set(_item, new $t());
                    _subcategory = _item;
                    _self.setSecondPresent();
                  break;
                  case 2:
                    _self.tree.get(_category).get(_subcategory).set(_item, new $t());
                    _self.setThirdPresent();
                  break;
               }
            }catch(e){            }
        });     
    //console.log(this.tree.fs_toJSON());
  },
  setThirdPresent: function(){ this.third_level = true; },
  setSecondPresent: function(){ this.second_level = true; },  
  getCategory: function(){
      _categories = [];
      this.tree.forEach(function(o){  _categories.push("<option value="+o.value.id+">"+o.key+"</option>") });         
      return _categories.join();
  },
  getCategoryEscaped: function(){
      _categories = [];
      this.tree.forEach(function(o){ _categories.push("<option value="+escapeHtml(o.value.id)+">"+escapeHtml(o.key)+"</option>") });         
      return _categories.join();
  }, 
  getSubcategory: function(category_key){
      _subcategories = [];
      if(this.tree.get(category_key) && this.tree.get(category_key).children)
        this.tree.get(category_key).children.forEach(function(o){ _subcategories.push("<option value="+o.value.id+">"+o.key+"</option>") });          
      if(!_subcategories.first()) _subcategories = ["<option value='0'>"+this._blank+"</option>"];

      //console.log("subcategory: "+_subcategories);
      return _subcategories.join();   
  },
  getSubcategoryEscaped: function(category_key){
      _subcategories = [];
      if(this.tree.get(category_key) && this.tree.get(category_key).children)
        this.tree.get(category_key).children.forEach(function(o){ _subcategories.push("<option value="+o.value.id+">"+o.key+"</option>") });          
      if(!_subcategories.first()) _subcategories = ["<option value='0'>"+this._blank+"</option>"];

      //console.log("subcategory: "+_subcategories);
      return _subcategories.join();   
  },
  getItems: function(category_key, subcategory_key){    
      _items = [];
      // console.log("category_key: "+category_key);
      // console.log("subcategory_key: "+subcategory_key);
      if(this.tree.get(category_key))
        if(this.tree.get(category_key).get(subcategory_key).children)
            this.tree.get(category_key).get(subcategory_key).children.forEach(function(o){ _items.push("<option value="+o.value.id+">"+o.key+"</option>") });

      // console.log("ITEMS: "+_items);
      return (_items.first()) ? _items.join() : false;
  },
  getItemsEscaped: function(category_key, subcategory_key){    
      _items = [];
      // console.log("category_key: "+category_key);
      // console.log("subcategory_key: "+subcategory_key);
      if(this.tree.get(category_key))
        if(this.tree.get(category_key).get(subcategory_key).children)
            this.tree.get(category_key).get(subcategory_key).children.forEach(function(o){ _items.push("<option value="+escapeHtml(o.value.id)+">"+escapeHtml(o.key)+"</option>") });

      // console.log("ITEMS: "+_items);
      return (_items.first()) ? _items.join() : false;
  },

  getCategoryList: function(){
      _categories = [];
      this.tree.forEach(function(o){  _categories.push(o.key) });
      return _categories;
  },

  getCategoryListForReports: function(){
      _categories = [];
      this.tree.forEach(function(o){  
        var arr = []
        arr.push(o.key);
        if(o.value && o.value.id)
          arr.push(o.value.id)
        _categories.push(arr) 
      });
      return _categories;
  },

  getSubcategoryList: function(category_key){
      //console.log(this.tree.get(category_key).children.fs_toJSON());
      return ((category_key && category_key != "-1") ? this.tree.get(category_key).children : new $H()) || $H()
  },
  
  getSubcategoryListWithNone: function(category_key){
      return ( category_key != "-1" ? this.tree.get(category_key).children : new $H()) || new $H()
  },

  getItemsList: function(category_key, subcategory_key){          
      //console.log(this.tree.get(category_key) + "  " + subcategory_key);
      return ((subcategory_key && subcategory_key != "-1" && this.tree.get(category_key)) ? this.tree.get(category_key).get(subcategory_key).children : new $H()) || new $H();
  },
  
  getItemsListWithNone: function(category_key, subcategory_key){          
      return ((subcategory_key != "-1" && this.tree.get(category_key)!='-1') ? 
              ( subcategory_key ? this.tree.get(category_key).get(subcategory_key).children : new $H()) : new $H() ) || new $H();
  },

  toString: function(){
      _self = this, _treeString = "";
      _self.tree.forEach(function(_category){
         _treeString += unescapeHtml(_category.key) + "\n";
         _category.value.children.forEach(function(_subcategory){
            _treeString += "\t" + unescapeHtml(_subcategory.key) + "\n";  
            _subcategory.value.children.forEach(function(_item){
                _treeString += "\t\t" + unescapeHtml(_item.key) + "\n";      
            });
         });
      });                              
      return _treeString;
  }, 
  toArray: function(){
        _self = this, _category_array = [];
        _self.tree.forEach(function(_category){  
            var _subcategory_array = [];
            _category.value.children.forEach(function(_subcategory){  
                var _item_array = [];
                _subcategory.value.children.forEach(function(_item){
                   _item_array.push([escapeHtml(_item.key), escapeHtml(_item.value.id)]);  
               });                                              
               _subcategory_array.push((_item_array.size()) ? [escapeHtml(_subcategory.key), escapeHtml(_subcategory.value.id), _item_array] : [escapeHtml(_subcategory.key), (_subcategory.value.id)]);               
            });               
           _category_array.push((_subcategory_array.size()) ? [escapeHtml(_category.key), escapeHtml(_category.value.id), _subcategory_array] : [escapeHtml(_category.key), escapeHtml(_category.value.id)]);
        });          
        return _category_array;      
  }
};

// Copy of specific functionalities of Hash from prototype.js 
var $H = function(object) {
  this._object = (object instanceof $H) ? object.toObject() : Object.assign({}, object);
  return this;
};

$H.prototype = {
  each: function(iterator, context) {
    var i = 0;
    for (var key in this._object) {
      var value = this._object[key], pair = [key, value];
      pair.key = key;
      pair.value = value;
      iterator.call(context, pair, i);
      i++;
    }
  },

  set: function(key, value) {
    return this._object[key] = value;
  },

  get: function(key) {
    if (this._object[key] !== Object.prototype[key])
      return this._object[key];
  },

  // Alias for each
  forEach: this.each,

};
(function( $ ){

  var methods = {
     init : function( options ) {
       return this.each(function(){
         var defaults = $.fn.nested_select_tag.defaults;
            
         var opts = $.extend( {}, defaults, options ),
            _tree = new NestedField(opts.data_tree),
            _category = $(this),
            _subcategory = $("#" + opts.subcategory_id),
            _item = $("#" + opts.item_id),
            _vals = (opts.initValues || {}),
            _disable_children = opts.disable_children;

         opts["default_option"] = "<option value=''>"+opts["include_blank"]+"</option>";   

         _category.bind("change", function(ev, params){
           // For Business Rules Set Options - Ignore trigger on change, when options are modified.
           if (params && params === "CHANGE_TYPE_PROGMATIC") {
             return;
           }
            var _items_present = false;

            _subcategory.html("");
            
            (_tree.getSubcategoryList(_category.val())).each(function(pair){
              _items_present = true;
              $("<option />")
                .html(pair.value.id)
                .val(pair.key)
                .attr('data-display-id', pair.value.display_id)
                .appendTo(_subcategory);
            });
            _subcategory.prepend(opts.sub_cat_default || opts.default_option);
            _subcategory.val("");
            
            _subcategory.trigger("change");
            _condition = (!_items_present || (!_category.val() || _category.val() == -1));

            //Hacks for powerselect to behave nicely with nested fields
            if (typeof($.fn.powerselect) != 'undefined') {
              if (_condition) {
                _subcategory.powerselect('disable');
              } else {
                _subcategory.powerselect('enable');
                _subcategory.powerselect('container').width(null);  //To make sure the width is set in the CSS.
              }  
            }

            _subcategory.prop("disabled", _disable_children && _condition).parent().toggle(!_condition); 
            // if((typeof ItilUtil != 'undefined') && (typeof ItilUtil != undefined)){
            //     ItilUtil.handleEllipsis(_subcategory.parent());
            // }
         });

         _subcategory.bind("change", function(ev, params){
           // For Business Rules Set Options - Ignore trigger on change, when options are modified.
           if (params && params === "CHANGE_TYPE_PROGMATIC") {
             return;
           }
            if(!_subcategory.data("initialLoad")){              
              _subcategory.val(_vals["subcategory_val"]);
              _subcategory.data("initialLoad", true);
            }else{
              if(!_item.get(0))
                opts.change_callback();
            }
            if(_tree.third_level){
              var _items_present = false;

              _item.html("");

              (_tree.getItemsList(_category.val(), _subcategory.val())).each(function(pair){
                _items_present = true;
                $("<option />")
                  .html(pair.value.id)
                  .val(pair.key)
                  .attr('data-display-id', pair.value.display_id)
                  .appendTo(_item);
              });

              _item.prepend(opts.item_cat_default || opts.default_option);
              _item.val("");

              _item.trigger("change");
              _condition = (!_items_present || (!_subcategory.val() || _subcategory.val() == -1));
              
              if (typeof($.fn.powerselect) != 'undefined') {
                if (_condition) {
                  _item.powerselect('disable');
                } else {
                  _item.powerselect('enable');
                  _item.powerselect('container').width(null); //To make sure the width is set in the CSS.
                }
              }
              _item.prop("disabled", _disable_children && _condition).parent().toggle(!_condition);
            }else{
              _item.closest(".level_3").remove();
              _item = $("#" + opts.item_id);
            }
            // if((typeof ItilUtil != 'undefined') && (typeof ItilUtil != undefined)){
            //     ItilUtil.handleEllipsis(_item.parent());
            // }
         });

         _item.bind("change", function(ev, params){
           // For Business Rules Set Options - Ignore trigger on change, when options are modified.
           if (params && params === "CHANGE_TYPE_PROGMATIC") {
             return;
           }
            if(_item.data("initialLoad")){
               opts.change_callback();             
            }else{              
              _item.val(_vals["item_val"]);
              _item.data("initialLoad", true);
            }
         });

         _category
          .val(_vals["category_val"])
          .trigger("change");
          

       });
     }
  };

  $.fn.nested_select_tag = function( method ) {
    
    if ( methods[method] ) {
      return methods[method].apply( this, Array.prototype.slice.call( arguments, 1 ));
    } else if ( typeof method === 'object' || ! method ) {
      return methods.init.apply( this, arguments );
    } else {
      $.error( 'Method ' +  method + ' does not exist on jQuery.nested_select_tag' );
    }    
  
  };

  // publicly accessible defaults
  $.fn.nested_select_tag.defaults = {
     data_tree: [],
     initValues: {},
     include_blank: "...",
     default_option: "<option value=''>...</option>",
     inline_labels: true,
     change_callback: function(){},
     disable_children: true,
     sub_cat_default: false,
     item_cat_default: false
  };


})( jQuery );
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
            _disable_children = opts.disable_children,
            _apply_workspace = opts['apply_workspace'] || false;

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
            _subcategory.val(_apply_workspace && _vals["subcategory_val"] || "");

            _subcategory.trigger("change", "SR_CHANGE_TYPE_PROGMATIC");
            _condition = (!_items_present || (!_category.val() || _category.val() == -1));

            //Hacks for Select2 to behave nicely with nested fields
            if (typeof($.fn.select2) != 'undefined') {
              if (_condition) {
                _subcategory.select2('disable');
              } else {
                _subcategory.select2('enable');
                _subcategory.select2('container').width(null);  //To make sure the width is set in the CSS.
              }  
            }

            _subcategory.prop("disabled", _disable_children && _condition).parent().toggle(!_condition); 
            if(typeof ItilUtil != 'undefined'){
                ItilUtil.handleEllipsis(_subcategory.parent());
            }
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
              _item.val(_apply_workspace && _vals["item_val"] || "");

              _item.trigger("change", "SR_CHANGE_TYPE_PROGMATIC");
              _condition = (!_items_present || (!_subcategory.val() || _subcategory.val() == -1));
              
              if (typeof($.fn.select2) != 'undefined') {
                if (_condition) {
                  _item.select2('disable');
                } else {
                  _item.select2('enable');
                  _item.select2('container').width(null); //To make sure the width is set in the CSS.
                }
              }
              _item.prop("disabled", _disable_children && _condition).parent().toggle(!_condition);
            }else{
              _item.closest(".level_3").remove();
              _item = $("#" + opts.item_id);
            }          

            if(typeof ItilUtil != 'undefined'){
                ItilUtil.handleEllipsis(_item.parent());
            }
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

         _category.val(_vals["category_val"]).trigger("change", "SR_CHANGE_TYPE_PROGMATIC");
       });
     },
      paginatedInit: function(options){
        return this.each(function(){
          var defaults = $.fn.nested_select_tag.defaults;
          var opts = $.extend( {}, defaults, options ),
              _category = $(this),
              _subcategory = $("#" + opts.subcategory_id),
              _item = $("#" + opts.item_id);

          _category.on("select2-selecting", function(e){
            _category.data({"default-value":e.choice.text,"default-id":e.choice.id});
            _subcategory.data({"parent-id":e.choice.pid || "","default-value":"","default-id":""}).val("");
          });  
          _category.bind("change", function(ev){
            methods.paginatedItemChange(ev, _category, _subcategory, opts);
          });

          _subcategory.on("select2-selecting", function(e){
            _subcategory.data({"default-value":e.choice.text,"default-id":e.choice.id || e.choice.text});
            _item.data({"parent-id":e.choice.pid || "","default-value":"","default-id":""}).val("");
          });
          _subcategory.bind("change", function(ev){
              if(_subcategory.data("initialLoad")){
                opts.change_callback();
              }
              methods.paginatedItemChange(ev, _subcategory, _item, opts);
          });

          _item.bind("change", function(){
              if(_item.data("initialLoad")){
                opts.change_callback();             
              }else{              
                _item.data("initialLoad", true);
              }
          });

          _category.trigger("change");
        });
      },
      paginatedItemChange: function(ev, item, child_item, opts){
          var _disable_children = opts.disable_children;
          var val = item.val() || item.data("default-value");
          var initialLoad = item.data("initialLoad");
          if(initialLoad){
            if(item.val() && unescapeHtml(item.val()) != item.data("default-value")){//To handle script based updation from TFS, Freshplugs, Apps, etc
              item.data("default-value", val);
              var pid = item.data("id") || "";
              item.data("id","");
              child_item.val("").data({"parent-id":pid,"parent-name":val});
            }
          }else{
            item.data("initialLoad", true);
          }
          if(child_item.get(0)){
            var field_name = child_item.data("field-name");
            var brUtilObj = new BRPopulateUtil(window.businessRulesFormValidator, field_name);
            if(item.data("child") || (!initialLoad && child_item.data("default-value").length)){//To handle page load scenario, where child_exists attr will be returned to html.erb, and deleted values 
              child_item.prop("disabled", _disable_children).parent().toggle(true); 
              item.data("child","");
            }else if(val.length && val != opts["include_blank"]){
              var params = {
                page: 1,
                search_params: ""
              }
              if(child_item.data("parent-id")){
                params.parent_id = child_item.data("parent-id");
              }else if(child_item.data("parent-name")){
                params.parent_name = child_item.data("parent-name");
              }else{
                child_item.prop("disabled", _disable_children && true).parent().toggle(false); 
              }
              var subQueryURL = child_item.data("remote-url");
              var paramStr = $.param(params);
              item.siblings("label").addClass("loading-right");
              privateApiAjax({
                url: subQueryURL,
                dataType: 'json',
                data: params,
                success: function (data) {
                    var _condition = data.results.length < 2;
                    var response = {
                      results: $.map(data.results, function (item) {
                        //Hacks for Select2 to behave nicely with nested fields
                        if (typeof($.fn.select2) != 'undefined') {
                          if (_condition) {
                            child_item.select2('disable');
                          } else {
                            child_item.select2('enable');
                            child_item.select2('container').width(null);  //To make sure the width is set in the CSS.
                          }  
                        }
                        if (item.id != ""){
                          if(brUtilObj.isEnabled && !brUtilObj.isValidChoice(item, item.display_id)){
                            return null;
                          }
                        }
                        var result_obj = {id: item.id || item.name || "", text: item.name || opts["include_blank"], pid: item.picklist_id};
                        return result_obj;
                      }), 
                      more: data.more, 
                    }
                    window.cachedPicklist[subQueryURL+paramStr] = response;
                    child_item.prop("disabled", _disable_children && _condition).parent().toggle(!_condition);
                    item.siblings("label").removeClass("loading-right");
                }
              });
            }else{
              child_item.prop("disabled", _disable_children && true).parent().toggle(false); 
            }
          child_item.trigger("change");
          child_item.select2("data",{id: "", text: opts["include_blank"]});
          }
          if(typeof ItilUtil != 'undefined'){
              ItilUtil.handleEllipsis(child_item.parent());
          }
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

  $.fn.paginated_nested_select_tag = function( ) {
    return methods.paginatedInit.apply( this, arguments );
  }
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
(function( $ ){

  var methods = {
     init : function( tree, options, value, _dataAttr ) {

       return this.each(function(){
        nested_rules_name = ""
        switch (value){
          case undefined:
          case 'value':
            nested_rules_name = 'nested_rules'
            break;
          default :
            nested_rules_name = value+"_nested_rules"
        } 
         var opts = $.extend( {}, $.fn.nestedselectreports.defaults, options ),
             _fields = opts.nested_fields,
             _init = opts.initData,
             category = $("<select name='"+value+"' />"),
             category_name = $("<input type='hidden' value='"+opts.category_name+"' name='name' />"),
             subcategory = $("<select />"),
             items = $("<select />"),
             special_cases = { '--':'Any Value', '':'None', '0':'None'},

             rule_type = $("<input type='hidden' name='rule_type' value='nested_rule' />"),
             nested_rules = $("<input type='hidden' name='"+nested_rules_name+"' value='' />"),
             pick_val_input = undefined;
             if(opts.nested_fields.subcategory.column_name != undefined || opts.nested_fields.subcategory.name == "sub_category"){
                //Added for reports
                pick_val_input = $("<input type='hidden' name='pick_val' />");
             }
             if (_dataAttr){ 
              category.data( _dataAttr);
              subcategory.data( _dataAttr);
              items.data( _dataAttr);
             }
          
           (tree.getCategoryListForReports()||[]).each(function(key){
              value = $.inArray(key[0], Object.keys(special_cases))!=-1 ? special_cases[key[0]] : key[1]
              $("<option />")
                .html(value)
                .val(key[0])
                .appendTo(category);
            });

         category
            .val(_init.value)
            .bind("change", function(ev){
              if(pick_val_input != undefined)
                  pick_val_input.val(jQuery(this).find(":selected").text());
              subcategory.empty();

              (tree.getSubcategoryListWithNone(category.val())).each(function(pair){
                value = $.inArray(pair.value.id, Object.keys(special_cases))!=-1 ? special_cases[pair.value.id] : pair.value.id
                    $("<option />")
                  .html(value)
                  .val(pair.key)
                  .appendTo(subcategory);   
            });

            subcategory.trigger("change");
         });

         subcategory.bind("change", function(ev){
          if(!subcategory.data("initialLoad")){         
            if(_init.nested_rules && _init.nested_rules[0]) subcategory.val(_init.nested_rules[0].value);
            subcategory.data("initialLoad", true);
          }
          if(tree.third_level){
            items.empty();
            (tree.getItemsListWithNone(category.val(), subcategory.val())).each(function(pair){
              value = $.inArray(pair.value.id, Object.keys(special_cases))!=-1 ? special_cases[pair.value.id] : pair.value.id
                  $("<option />")
                    .html(value)
                    .val(pair.key)
                    .appendTo(items);
            });  
            items.trigger("change");
          }else{
            //methods.setNestedRule(nested_rules, _fields.subcategory.name, subcategory.val(), _fields.items.name, items.val());
            methods.setNestedRule(nested_rules, _fields.subcategory, subcategory, _fields.items, items);
          }
          methods.hideEmptySelectBoxes(this)
         })

         items.bind("change", function(ev){
            if(!items.data("initialLoad")){
              if(_init.nested_rules && _init.nested_rules[1]) items.val(_init.nested_rules[1].value);
              items.data("initialLoad", true);
            }
            //methods.setNestedRule(nested_rules, _fields.subcategory.name, subcategory, _fields.items.name, items);
            methods.setNestedRule(nested_rules, _fields.subcategory, subcategory, _fields.items, items);
            methods.hideEmptySelectBoxes(this)
         });

         if(opts.type == "event"){
           $(this).append(category)
                   .append(category_name)
                   .append($("<div/>").append(subcategory));

            if(tree.third_level){ 
              $(this).append($("<div/>").append(items));
            }
             
            $(this).append(rule_type)
                   .append(nested_rules);  
         }else if(opts.type != "action"){
            $(this).append(category)
                   .append(category_name)
                   .append(subcategory);

            if(tree.third_level)
              $(this).append(items);

            //Added for reports
            if(pick_val_input != undefined)
              $(this).append(pick_val_input);

            $(this).append(rule_type)
                   .append(nested_rules);
         }else{
            category_name.prop("value", "set_nested_fields");
            $(this).append(category_name)
                   .append("<input type='hidden' name='category_name' value='"+opts.category_name+"' />")
                   .append(category)
                   .append(nested_rules)
                   .append(subcategory);

            if(tree.third_level)
              $(this).append(items);
         }

         var selectopts = { minimumResultsForSearch : 10 }
        if(_init.value==''){
          $(category).attr('placeholder', 'None');
        } // Hack coz select2 takes the first value as placeholder,
              // when its value is set to null

          if (_init.nested_rules) {
            for(i=0; _init.nested_rules.length > i; i++){
              if(_init.nested_rules[i].value==''){ 
                switch(i){
                  case 0:               
                    $(subcategory).attr('placeholder', 'None');
                    break;
                  case 1:
                    $(items).attr('placeholder', 'None');
                    break;
                  }
              }
            }
          }
          if (_init.nested_rules && _init.nested_rules[0].value == '') {
            $(subcategory).attr('placeholder', 'None');
          }
          if (_init.nested_rules && _init.nested_rules[1] && _init.nested_rules[1].value == '') {
            $(items).attr('placeholder', 'None');
          }
         category.select2(selectopts)
         subcategory.select2(selectopts)
         items.select2(selectopts)
         category.trigger("change"); 
         methods.hideEmptyDropdown(category);
         methods.hideEmptyDropdown(subcategory);
         methods.hideEmptyDropdown(items);
       });

     }, 
     hideEmptyDropdown: function(data) {
        setTimeout(function() {
            var options = $.map(jQuery(data).children('option'), function(opt){ return opt.value});
            if (jQuery(data).children('option').length == 0 || ''+options == ''+["--"] || ''+options == ''+[""]) {
                jQuery(data).prev().hide();
            }
        }, 300);
     },
     hideEmptySelectBoxes : function(select_box){
        options = $.map(select_box.options, function(opt){ return opt.value})
        // Below used ''+[] for converting arrays to strings n comapring
        if(select_box.options.length == 0 || ''+options == ''+["--"] || ''+options == ''+[""] || '' + options == '' + ["0"]){
          $(select_box).prev().css('display','none');
        }else{
          $(select_box).prev().css('display','block');
        }
    },

     setNestedRule : function( nested_rules, subcategory, subcategory_select, item, item_select ){
      var subcategory_name = subcategory.name,
      item_name = item.name,
      sub_val = subcategory_select.val(),
      item_val = item_select.val();
      if(subcategory.column_name != undefined || subcategory.name == "sub_category"){
        //Added for reports handling
        var pick_subcategory_val = subcategory_select.find(":selected").text();
        pick_item_val = item_select.find(":selected").text(),
        item_str = "",
        result_arr = "[{\"name\": \""+subcategory_name+"\", \"value\":\""+sub_val+"\", \"pick_val\": \"" + pick_subcategory_val + "\", \"label\": \""+subcategory.label +"\", \"column_name\": \""+ subcategory.column_name +"\" }";
        // Modified as JSON.stringify fucniton was modified in chat
        if(item_name != undefined){
          item_str = ",{\"name\": \""+item_name+"\"  , \"value\":\""+item_val+"\", \"pick_val\": \"" + pick_item_val + "\", \"label\": \""+item.label +"\", \"column_name\": \""+ item.column_name +"\"}";
          result_arr=result_arr.concat(item_str);
        }
        result_arr+="]";
        nested_rules.val(result_arr);
      }
      else{
          if (item_name)
            item_val = ', { "name" : "'+item_name+'", "value" : "'+( item_val ||'')+'" }' ;
          else
            item_val = "";
          nested_rules.val('[{ "name" : "'+subcategory_name+'", "value" : "'+(sub_val || '')+'" }'+item_val+']');  
      }
     }
  };

  $.fn.nestedselectreports = function( method ) {
    
    if ( methods[method] ) {
      return methods[method].apply( this, Array.prototype.slice.call( arguments, 1 ));
    } else if ( typeof method === 'object' || ! method ) {
      return methods.init.apply( this, arguments );
    } else {
      $.error( 'Method ' +  method + ' does not exist on jQuery.nestedselect' );
    }    
  
  };

  // publicly accessible defaults
  $.fn.nestedselectreports.defaults = {
     category_name:  "",
     nested_fields: { subcategory : { name : "", label : "" }, items : { name : "", label : "" } },
     initData: ({value:"", nested_rules:[{value:""}, {value:""}]})
  };


})( jQuery );
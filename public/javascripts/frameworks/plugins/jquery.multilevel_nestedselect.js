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
      var opts = $.extend( {}, $.fn.multilevel_nestedselect.defaults, options ),
          _fields = opts.nested_fields,
          _init = opts.initData,
          category = $("<select name='"+value+"' />"),
          category_name = $("<input type='hidden' value='"+opts.category_name+"' name='name' />"),
          multilevel_key = $("<input type='hidden' value='"+opts.multilevel_key+"' name='multilevel_key' />"),
          subcategory = $("<select />"),
          items = $("<select />"),
          special_cases = { '--': I18n.t('js_translations.any_value'), '': I18n.t('js_translations.none'), '0': I18n.t('js_translations.none') },

          rule_type = $("<input type='hidden' name='rule_type' value='nested_rule' />"),
          nested_rules = $("<input type='hidden' name='"+nested_rules_name+"' value='' />"),
          self = $(this);
        
        if (_dataAttr){ 
          category.data( _dataAttr);
          subcategory.data( _dataAttr);
          items.data( _dataAttr);
        }

        (tree.getCategoryList()||[]).each(function(pair){
          value = $.inArray(pair.value.id, Object.keys(special_cases))!=-1 ? special_cases[pair.value.id] : pair.value.id;
          var is_multilevel_option = tree.getSubcategoryList(value).get('field_choices');
          $("<option />").attr('class', is_multilevel_option ? 'multilevel-opt' : '')
            .html(value)
            .val(pair.key)
            .appendTo(category);
        });

        var category_val = _init.multilevel_key ?  _init.multilevel_key : _init.value;
        category
          .val(category_val)
          .bind("change", function(ev, is_trigger){
            $('#wf-sr-fields').addClass('hide');
            if(category.val() == "sr_custom_fields") {
              // category.select2('val', '');
              ev.stopPropagation();
              $(ev.target).closest('.filter-row').find('.filter').addClass('sr_field');
              $('#wf-sr-fields').removeClass('hide');
            }
            subcategory.empty();

            if(!multilevel_key) {
              var $multilevelKey = self.length && self.find('input[name="multilevel_key"]'),
                opts = $.extend( {}, $.fn.multilevel_nestedselect.defaults, options ),
                multilevelText = category.find('.multilevel-opt-nav').text(),
                multilevel_key = $("<input type='hidden' value='"+opts.multilevel_key+"' name='multilevel_key' />");
              
              if($multilevelKey.length) {
                $multilevelKey.val(multilevelText);
              } else {
                multilevel_key.val(multilevelText);
                self.append(multilevel_key);
              }
            }
            
            // to handle action node data
            if(_init.parent_value && _init.multilevel_key){
               _init.parent_value = false;
            }

            if(_init.additionalData && 
              _init.additionalData.parent_value &&
              _init.additionalData.parent_value == "service_request_fields") {
              
              var data = _init.additionalData,
                  name = data.value,
                  item_id = data.item_id,
                  field_id = data.field_id,
                  multilevel_key = data.parent_value
                  label = data.nested_label;
              var option = '<option class="hide" value="' + name +'" item_id="'+ item_id +'" field_id="'+ field_id +'" parent_value="'+ multilevel_key +'">'+ label +'</option>';
              
              methods.setNestedRule(nested_rules, _fields.subcategory.name, subcategory.val(), _fields.items.name, items.val())
              category.append(option);
              category.select2('val', name);
              _init.additionalData = null;
              _init.parent_value = null;
              ev.stopPropagation();
              return false;
            }

            
            // Back Nav - Child to parent level navigation
            if(category.val() == 'parent_value' && is_trigger == undefined){
              _init.parent_value = false;
              category.empty();
              (tree.getCategoryList()||[]).each(function(pair){
                value = $.inArray(pair.value.id, Object.keys(special_cases))!=-1 ? special_cases[pair.value.id] : pair.value.id;
                var is_multilevel_option = tree.getSubcategoryList(value).get('field_choices');
                $("<option />").attr('class', is_multilevel_option ? 'multilevel-opt' : '')
                  .html(value)
                  .val(pair.key)
                  .appendTo(category);
              });
              category.select2('val', '');
              category.select2('open');
              category.trigger("change");
              return;
            }
            var subcategoryList = tree.getSubcategoryListWithNone(category.val());
            if (options.handleNoChildFirstCategory && !Object.keys(subcategoryList._object).length && _init.parent_value) {
              // if 1st category is not having subcategory then multilevel_key handling is not proper; so setting placeholder to continue/execute the flow
              subcategoryList._object['parent_value'] = _init.parent_value;
              options.handleNoChildFirstCategory = false;
            }
            subcategoryList.each(function(pair){
              if (pair[0] == "field_choices" || _init.parent_value){
                if(_init.parent_value){
                  var category_val = _init.parent_value;
                  value = tree.getFieldList(_init.parent_value);
                }
                else{
                  var category_val = category.val();
                  value = $.inArray(pair.value.id, Object.keys(special_cases))!=-1 ? special_cases[pair.value.id] : pair.value.id;
                }

                category.empty();
                items.empty();
                subcategory.empty();
                $("<option class='multilevel-opt-nav'/>")
                      .html(category_val)
                      .val("parent_value")
                      .appendTo(category);
                for (var key in value){
                    $("<option class='multilevel-pill "+ key +"'/>")
                      .html(value[key])
                      .val(key)
                      .appendTo(category);
                }
                category.trigger("change", true);
                subcategory.trigger("change");
                items.trigger("change");
                if (pair[0] == "field_choices"){
                  var child_val = category_val == _init.multilevel_key ? _init.value :  Object.keys(value)[0];
                  category.select2('val', child_val);
                  if(child_val == "sr_custom_fields") {
                    category.trigger('change');
                  }
                  if(category.is(':visible'))
                     category.select2('open');
                }else{
                  category.select2('val', _init.value);
                }
              }else{
                value = $.inArray(pair.value.id, Object.keys(special_cases))!=-1 ? special_cases[pair.value.id] : pair.value.id                
                $("<option />")
                  .html(value)
                  .val(pair.key)
                  .appendTo(subcategory);
              }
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
            methods.setNestedRule(nested_rules, _fields.subcategory.name, subcategory.val(), _fields.items.name, items.val());
          }
          methods.hideEmptySelectBoxes(this);
        })

        items.bind("change", function(ev){
          if(!items.data("initialLoad")){
            if(_init.nested_rules && _init.nested_rules[1]) items.val(_init.nested_rules[1].value);
            items.data("initialLoad", true);
          }

          methods.setNestedRule(nested_rules, _fields.subcategory.name, subcategory.val(), _fields.items.name, items.val());
          methods.hideEmptySelectBoxes(this);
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
            if ((opts.node_type == 'reader' && !opts.initData.additionalData.parent_value) || (opts.initData.additionalData && opts.initData.additionalData.value)){
              category.attr('value', opts.initData.additionalData.value)
            }
            $(this).append(category)
                   .append(category_name)
                   .append(multilevel_key)
                   .append(subcategory);

            if(tree.third_level)
              $(this).append(items);

            $(this).append(rule_type)
                   .append(nested_rules);
        }else{
            category_name.prop("value", "set_nested_fields");
            $(this).append(category_name)
                   .append(multilevel_key)
                   .append("<input type='hidden' name='category_name' value='"+opts.category_name+"' />")
                   .append(category)
                   .append(nested_rules)
                   .append(subcategory);
            if(tree.third_level)
              $(this).append(items);
        }

        var selectopts = { minimumResultsForSearch : 10,
                          formatSelection: methods.formatSelectionText,
                          formatResult: methods.formatOptionText }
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
        if (_init.nested_rules &&  _init.nested_rules.length > 0 && _init.nested_rules[0].value == '') {
          $(subcategory).attr('placeholder', 'None');
        }
        if (_init.nested_rules &&  _init.nested_rules.length > 0 &&_init.nested_rules[1] && _init.nested_rules[1].value == '') {
          $(items).attr('placeholder', 'None');
        }
        category.select2(selectopts)
        subcategory.select2(selectopts)
        items.select2(selectopts)
        category.trigger("change", true); 
        methods.hideEmptyDropdown(category);
        methods.hideEmptyDropdown(subcategory);
        methods.hideEmptyDropdown(items);
      });
    },

    formatSelectionText: function(state){
      if(state.css && state.css.indexOf('multilevel-pill') > -1){
        return jQuery(state.element).siblings().eq(0).text() + '.' + state.text;
      }
      return state.text;
    },
    
    formatOptionText: function(state){
      if(state.css == 'multilevel-opt'){
        return state.text + '<i class="ficon-arrow-right ml8 pull-right"></i>';
      }
      else if(state.css == 'multilevel-opt-nav'){
        return '<i class="ficon-arrow-left mr8"></i>' + state.text;
      }
      return state.text;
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
      if(select_box.options.length == 0 || ''+options == ''+["--"] || ''+options == ''+[""]){
        $(select_box).prev().css('display','none');
      }else{
        $(select_box).prev().css('display','block');
      }
    },

    setNestedRule : function( nested_rules, subcategory_name, subcategory, item_name, item ){
      item_val = "";
      // set value using jquery data
      var val_obj = [{ name: subcategory_name, value: subcategory || '' }];
      if(item_name){
        item_val = ', { "name" : "'+item_name+'", "value" : "'+(item||'')+'" }';
        val_obj.push({ name: item_name, value: item || ''});
      }
      nested_rules.val('[{ "name" : "'+subcategory_name+'", "value" : "'+(subcategory||'')+'" }'+item_val+']');
      nested_rules.data('value', val_obj);
    }
  };

  $.fn.multilevel_nestedselect = function( method ) {
    
    if ( methods[method] ) {
      return methods[method].apply( this, Array.prototype.slice.call( arguments, 1 ));
    } else if ( typeof method === 'object' || ! method ) {
      return methods.init.apply( this, arguments );
    } else {
      $.error( 'Method ' +  method + ' does not exist on jQuery.multilevel_nestedselect' );
    }    
  
  };

  // publicly accessible defaults
  $.fn.multilevel_nestedselect.defaults = {
   category_name:  "",
   multilevel_key: "",
   nested_fields: { subcategory : { name : "", label : "" }, items : { name : "", label : "" } },
   initData: ({value:"", nested_rules:[{value:""}, {value:""}]})
  };


})( jQuery );
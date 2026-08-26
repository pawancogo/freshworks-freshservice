/**
* @author venom
*/

function init(formContainer, dialogContainer, displayContainer, language, propertiesContainer, hasLookupAccess){
    // Remove all instances of  hasLookupAccess during ERM flag cleanup 
    var assetStateNameMap = {};
    jQuery.validator.addMethod("nestedTree", function(value, element, param) {
      _condition = true;
      if(sourceData.field_type == "nested_field"){
        nestedTree.readData(value);
        _condition = nestedTree.second_level;
      }
      return _condition;
    }, "You need atleast one category & sub-category");
    jQuery.validator.addMethod("uniqueNames", function(value, element, param) {
      _condition = true;
      levels = [1, 2, 3];
      if(sourceData.field_type == "nested_field"){
        current_level = jQuery(element).data("level");
        levels.each(function(i){
          if(current_level == i || !_condition) return;
          _condition = (jQuery("#agentlevel"+i+"label").val().fs_strip().toLowerCase() != jQuery(element).val().fs_strip().toLowerCase())
        });
      }
      return _condition;
    }, "Label should not be same as other two levels");

    // Map any document related actions here
    jQuery(document).keyup(function(e){
       if (e.keyCode == 27) { jQuery("#cancel-button").trigger("click"); } // Capturing ESC keypress event to make dialog hide after it becomes open
    });

    jQuery(document)
      .on({
        "keyup": function(ev){
          if(jQuery(this).data("companionEmpty")) jQuery(this).parent().parent().find("input[name=customer_display_name]").val(this.value);
        },
        "focus": function(ev){
          _entity = jQuery(this).parent().parent().find("input[name=customer_display_name]");
          jQuery(this).data("companionEmpty", (_entity && _entity.val().fs_strip() === ""));
        }
    }, "input[rel='status-companion']");

    // Init for Dropdown textarea
    dialogContainer.find("#nestedTextarea")
        .bind("focusin", function(ev){
          jQuery(this).prop("rows", 18);
        })
        .tabby();
    dialogContainer.find("#nestedDoneEdit").click(function(ev){
          ev.preventDefault();
          nestedTree.readData(dialogContainer.find('#nestedTextarea').val());
          dialogContainer.find("#nestedTextarea").trigger("blur");
          dialogContainer.find("#nest-category").html(nestedTree.getCategoryEscaped()).trigger("change");
          setTimeout(hideNestedTextarea(dialogContainer), 200);
    });
    dialogContainer.find("#nest-category").change(function(ev){
        dialogContainer.find("#nest-subcategory").html(nestedTree.getSubcategoryEscaped(jQuery(this).children('option:selected').text())).trigger("change");
    });
    dialogContainer.find("#nest-subcategory").change(function(ev){
        dialogContainer.find("#nest-item").html(nestedTree.getItemsEscaped(dialogContainer.find("#nest-category option:selected").text(), jQuery(this).children("option:selected").text()));
    });
    dialogContainer.find("#nested-edit-button").click(function(ev){
        ev.preventDefault();
        showNestedTextarea(dialogContainer);
    });

    function showNestedTextarea(dialog){
      dialog.find('#nestedTextarea-error').hide();
      dialog.find("#nestedEdit").slideDown();
      dialog.find("#nested-selectboxs").slideUp();
    }

    function hideNestedTextarea(dialog){
      if(!dialog.find("#nestedTextarea").hasClass("error")){
        dialog.find("#nestedEdit").slideUp();
        dialog.find("#nested-selectboxs").slideDown();
      }
    }

    //For cc option to show

     dialogContainer.find("#portalcc_id").click(function(ev){
        dialogContainer.find("#cc_to_option").toggle();
      });

    function constFieldDOM(dataItem, container){
       var fieldContainer = container || jQuery("<li />");

       // console.log("Inside constField");
       // console.log(dataItem);
       fieldContainer.empty();

       var label = jQuery("<label />").append(dataItem.label);
       var field = jQuery("<div />");

       var fieldAttr = '';

       switch(dataItem.dom_type) {
          // case 'requester':
          //    dataItem.type = "text";
          // break;
          case 'dropdown_blank':
             dataItem.type = "dropdown";
          break;
          case 'html_paragraph':
             dataItem.type = "paragraph";
          break;
          default:
             dataItem.type = dataItem.dom_type;
       }

       switch(dataItem.dom_type) {
          case 'text':
          case 'number':
          case 'integer':
          case 'bigint':
             field.append('<input type="text" '+fieldAttr+' disabled="true" />');
             fieldContainer.append(label);
          break;
          // case 'requester':
          //    field.append('<input type="text" '+fieldAttr+' disabled="true" />');
          //    field.append('<span>&nbsp;<a href="#" class="underline">Add cc</a></span>');
          //    fieldContainer.append(label);
          // break;

          case 'checkbox':
           field.append('<input type="checkbox" readonly'+ fieldAttr +' />' + dataItem.label );
          break;

          case 'dropdown':
          case 'dropdown_blank':
            if(dataItem.field_type == "nested_field"){
             nestedTree = new NestedField(dataItem.choices);
             category = jQuery("<select />").append(nestedTree.getCategory());
             field.wrapInner(category);
             fieldContainer.append(label);
            }
            else{
               if(dataItem.field_type == "default_asset_state"){
                 dataItem.choices.each(function(item){
                   field.append("<option value=" + item.state_id + ">" + translateAssetStateName(item.name) + "</option>");
                 });
                }else if(dataItem.field_type == "default_health"){
                  field.append("<option value='0' selected>-- "+ I18n.t('js_translations.cmdb.choose') +" --</option>");
                }else if(dataItem.field_type == "custom_lookup"){
                  field.append("<option>" + I18n.t("js_translations.form_fields.lookup_text", {field_name: dataItem.label }) + "</option>");
                }else{
                jQuery(dataItem.choices).each(function(ci, choice){
                  field.append("<option " + choice[1] + ">" + choice[0] + "</option>");
                });
               }
             field.wrapInner("<select "+fieldAttr+"/>");
             fieldContainer.append(label);
           }

          break;

          case 'paragraph':
          case 'html_paragraph':
             field.append('<textarea disabled="true"'+fieldAttr+'></textarea>');
             fieldContainer.append(label);
          break;
          case 'date':
            var placeholder = getDateFormat("datetime_placeholder");
           field.append('<div class="date_time_box"><input class="datepair date hasDatepicker valid" size="30" type="text" placeholder="' + placeholder +'"  /><input readonly class="datepair time ui-timepicker-input" size="30" type="text" placeholder="HH:MM" autocomplete="off"></div>');
            fieldContainer.append(label);
            break;
       }

       fieldContainer.addClass((dataItem.field_type == "nested_field")?"nestedfield":dataItem.dom_type).append(field);
       // console.log((dataItem.field_type == "nested_field")?"nestedfield":dataItem.dom_type);
       jQuery(field).prepend("<span class='overlay-field' />");
       if (dataItem.action) ticket_fields_modified = true;
       fieldContainer.data("raw", dataItem);

       return fieldContainer;
    }

    function getFreshField(type, field_type){
       var freshField             = fieldTemplate.toObject();
           freshField.field_type  = field_type;
           freshField.dom_type    = type;

       if (field_type == 'nested_field'){
          text = "category 1 \n"+
                 "\tsubcategory 1\n"+
                 "\t\titem 1\n"+
                 "\t\titem 2\n"+
                 "\tsubcategory 2\n"+
                 "\t\titem 1\n"+
                 "\t\titem 2\n"+
                 "\tsubcategory 3\n"+
                 "category 2 \n"+
                 "\tsubcategory 1\n"+
                 "\t\titem 1\n"+
                 "\t\titem 2\n";
          freshField.choices = text;
          freshField.levels = [{level: 2, label: language.untitled + ' 2'},{level: 3, label: language.untitled +  ' 3'}];
       }else if (type == 'dropdown'){
          freshField.choices = [[language.first_choice, 0], [language.second_choice, 0]];
       }
       return freshField;
    }

    function getCustomFieldJson(){
       var allfields = $A();
       displayContainer.find("li").each(function(index, domLi){
          var data = jQuery(domLi).data("raw");
          if(typeof data != "undefined" ){
            delete data.portalcc;
            delete data.portalcc_to;
            delete data.dom_type;
            delete data.level_three_present;
            allfields.push(data);
          }
       });
       return allfields;
    }

    function feedCiFieldJsonForm(arg) {
      jQuery(arg).each(function(index, dataItem){
        var a = "<h3 class='field_header'> "+ I18n.t('js_translations.cmdb.ci_type_fields.properties.header', {ci_type_label: dataItem.label}) +"</h3>";
        if(arg.length != index+1) {
          a += "<ul class='accordion prop_info'>" + I18n.t('js_translations.cmdb.ci_type_fields.properties.watermark', {ci_type_label: dataItem.label}) + "</ul>";
        } else  {
          a += "<ul class='accordion ui-form prop_info drgndrp_form_wrap' id='ci_type'> </ul>";
        }
        displayContainer.append(a);
        // console.log(dataItem.citypefield);
        if(dataItem.citypefield.length == 0)  {
          jQuery("#ci_type").append('<p class="drgndrp_label_txt">' + I18n.t('js_translations.drag_drop_intro') + '</p>');
        } else if(arg.length == index+1) {
          feedJsonForm(dataItem.citypefield, jQuery("#ci_type"));
          jQuery("#ci_type").removeClass("prop_info drgndrp_form_wrap");
        }
      });
    }

    function feedJsonForm(formInput,arg){
       jQuery(formInput).each(function(index, dataItem){
          var dom = constFieldDOM(dataItem);
          arg.append(dom);
       });
    }

    // if(!ci_enabled) {
    //   feedJsonForm(fieldFeed,displayContainer);
    // } else  {
      feedCiFieldJsonForm(fieldFeed);
    // }

    jQuery(document).ready(function(){
      jQuery('.accordion').children('li').hide();
      jQuery('.accordion').last().children('li').show();
      jQuery('.accordion').last().prev().children().html('-');
    });

    var _sortable, sortableSelector = 'ul#custom_ci_type_field_form > ul:last';
    if(displayContainer.children("ul").length > 0){
      _sortable = jQuery(sortableSelector);
    }else{
      _sortable = displayContainer;
      sortableSelector = displayContainerSelector;
    }

    jQuery("#custom_fields li")
       .draggable({
          connectToSortable: sortableSelector,
          helper: "clone",
          stack:  "#custom_fields li",
          revert: "invalid"
      });

    _sortable
       .sortable({
          revert: true,
          stop: function(ev, ui) {
                   if(ui.item.data("fresh")){
                     field_label = ui.item.text();
                     type = ui.item.data('type');
                     field_type = ui.item.data('fieldType'); 
                     if(type)
                        showFieldDialog(constFieldDOM(getFreshField(type, field_type), ui.item));

                     ticket_fields_modified = true;
                   }
                }
             })
       .droppable();

    jQuery(".customchoices")
       .sortable({
          items: 'fieldset',
          handle: ".sort_handle",
          stop: function(ev){
             saveAllChoices();
          }
       });

    if(jQuery.browser.msie) {
       jQuery(".ui-custom-form li").hover(function(){
          jQuery(this).addClass("hover");
       }, function(){
          jQuery(this).removeClass("hover");
       });
    }

    dialogContainer.find("#close_button, #cancel-button").click(function(e){
      if(jQuery(SourceField).data("fresh"))
         jQuery(SourceField).remove();
      hideDialog();
    });

    function innerLevelExpand(checkbox){
      if(typeof checkbox !== 'undefined' && checkbox !== null)
        if(checkbox.checked){
          dialogContainer.find("#"+checkbox.getAttribute("toggle_ele"))
            .children("label")
            .removeClass("disabled")
            .children("input:checkbox")
            .attr("disabled", false);
        }else{
          dialogContainer.find("#"+checkbox.getAttribute("toggle_ele"))
            .find("label")
            .addClass("disabled")
            .children("input:checkbox")
            .prop("checked", false)
            .prop("disabled", true);
        }
    }

    dialogContainer.find("#nestedConfig")
       .find("input:checkbox")
       .bind("change", function(e){
                innerLevelExpand(this);
           });

    function addChoiceinDialog(data, dom){
       dom  = dom  || dialogDOMMap.choices;
       data = data || [ '', 0 ];
       var _element = jQuery("<input type='text' />");
       // if (data[0] == "Incident" || data[0] == "Service Request"){
       //  _element.attr("disabled", true);
       //  jQuery("#DropFieldChoices #addchoice").hide();
       // }
       var inputData =      _element
                            .val(unescapeHtml(data[0]))
                            .attr("data_id", data[1])
                            .change(function(){jQuery("#ChoiceListValidation").next("label").hide();});
       var dropSpan  = jQuery("<span class='dropchoice' />").append(inputData);
       var _field = jQuery("<fieldset />")
                          .append("<span class='sort_handle' />")
      // if (!(data[0] == "Incident" || data[0] == "Service Request")){
       _field.append("<i class=\"rounded-minus-icon delete deleteChoice\"></i>")
      // }else{
      //  _field.append('<img />')
      // }
        _field
          .append(dropSpan)
          .appendTo(dom);
    }

    function translateAssetStateName(assetState) {
      var assetStateName = assetState.split(' ').join('_').toLowerCase();
      return language.assetState[assetStateName] || assetState;
    }

    function addStatusinDialog(_data){
      _template = dialogContainer.find("#assetStateTemplate").template();
      _data = _data || [{ state_id : 0, name : "" }]
      _data.each(function(item){
        if(item.is_default && !assetStateNameMap.translated) {
          assetStateNameMap[item.state_id] = item.name; 
          item.name = translateAssetStateName(item.name);
        }
        jQuery.tmpl( _template, item ).appendTo( (item.deleted) ? "#assetstatechoicesdeleted" : "#assetstatechoices" );
      });
      assetStateNameMap.translated = true;
    }

    function getAllStatusChoices(){
      var allstatus = [];
      jQuery.each(dialogContainer.find("#statuschoices fieldset"), function(i, item){
        var _status = $H();
        jQuery.each(jQuery(item).find("input"), function(_i, _item){
          _value = _item.value;
          if(_item.type == "checkbox")
            _value = (jQuery(_item).prop("checked"));

          if(_item.name == "status_id")
            _value = parseInt(_item.value);

          if(_item.name == "customer_display_name")
            _value = _item.value || jQuery(_item).parent().parent().find("input[name=name]").val();

          _status.set(_item.name, _value);
        });
        allstatus.push(_status.toObject());
      });
      return allstatus;
    }

    function getAllStateChoices(){
      var allstatus = [];
      jQuery.each(dialogContainer.find("#assetstatechoices fieldset"), function(i, item){
        var _status = $H();
        jQuery.each(jQuery(item).find("input"), function(_i, _item){
          _value = _item.value;
          if(_item.type == "checkbox")
            _value = (jQuery(_item).prop("checked"));

          if(_item.name == "state_id")
            _value = parseInt(_item.value);

          if(_item.name == "customer_display_name")
            _value = _item.value || jQuery(_item).parent().parent().find("input[name=name]").val();

          _status.set(_item.name, _value);
        });
        allstatus.push(_status.toObject());
      });
      return allstatus;
    }



    function getAllChoices(dom){
       var choices = $A();
       dom.find('fieldset').each(function(choiceset){
          var temp        = [ '', 0 ],
              input_box   = jQuery(this).find("span.dropchoice input");

              temp[0]     = escapeHtml(input_box.val());
              temp[1]     = input_box.attr("data_id");

          if(jQuery.trim(temp[0]) !== '') choices.push(temp);
       });
       return choices;
    }

    dialogContainer.on('click', "#DropFieldChoices .deleteChoice", function(){
                        if(jQuery(this).parent().siblings().length !== 0) {
                          jQuery(this).parent().remove();
                          saveAllChoices();
                        }
                      });

    dialogContainer.on('click', '#statuschoices .deleteChoice', function(){
                        if(jQuery(this).hasClass('disabled')) return;
                          jQuery(this)
                            .parent()
                            .hide()
                            .find("input[name=deleted]")
                            .prop("checked", true);
                      });
    dialogContainer.find("#assetstatechoices .deleteChoice").off();
    dialogContainer.on('click', '#assetstatechoices .deleteChoice', function(){
                        if(jQuery(this).hasClass('disabled')) return;
                          jQuery(this)
                            .parent()
                            .hide()
                            .find("input[name=deleted]")
                            .prop("checked", true);
                      });

    dialogContainer.on('click', '#addchoice', function(){
                         addChoiceinDialog();
                      });

    dialogContainer.on('click', '#addstatus', function(){
        addStatusinDialog();
      });

    function saveAllChoices(){
       var sourceData = $H(jQuery(SourceField).data("raw"));
           sourceData.set("choices", sourceData.get('field_type') === 'default_asset_state' ? getAllStateChoices() : getAllChoices(dialogDOMMap.choices));
           setAction(sourceData, "edit");
       constFieldDOM(sourceData.toObject(), jQuery(SourceField));
    }

    function hideDialog(){
       checkFieldCount();
       dialogContainer.css({"visibility":"hidden"});
       dialogContainer.find("#nestedTextarea").prop("rows", 6);
       formContainer.find("#update_submit").prop("disabled", false);
       dialogHidden = true;
    }

    function setAction(obj, action){
       switch(action){
          case "edit":
             if(obj.get('action') != "create") obj.set('action', action);
          break;
       }
    }

    function checkFieldCount()  {
      if (jQuery("#ci_type p").length == 0 ) { jQuery("#ci_type").append('<p class="drgndrp_label_txt">'+ I18n.t('js_translations.drag_drop_intro') +'</p>').addClass("prop_info drgndrp_form_wrap"); }
      (jQuery("#ci_type").children('li:visible').length > 0) ? jQuery("#ci_type").addClass('stuffed') : jQuery("#ci_type").removeClass('stuffed');
    }

    function DialogOnLoad(sourceField){
      // Dialog Population Method
      checkFieldCount();
      try {
          propertiesContainer.find(':input').each(function() {
              switch(this.type) {
                  case 'text':
                  case 'textarea':
                      jQuery(this).val('');
                      break;
              }
          });
          dialogContainer.find("#ChoiceListValidation").next("label").hide();
          jQuery(SourceField).removeClass("active");
          SourceField = sourceField;
          sourceDomMap = { "label": jQuery(sourceField).find("label") };

          jQuery(sourceField).addClass("active");

          sourceData = jQuery(sourceField).data("raw");
          dialogDOMMap.field_type.val(sourceData.type);
          dialogDOMMap.label.val(unescapeHtml(sourceData.label));
          if(formContainerSelector.toLowerCase().indexOf("ticket") != -1){
            dialogDOMMap.label_in_portal.val(sourceData.label_in_portal);
          }
          // console.log(sourceData.field_type)
          dialogDOMMap.description.val(sourceData.description);

          dialogContainer.find("label.overlabel").overlabel();

          dialogDOMMap.choices.empty();
          dialogContainer.find("#nestedContainer").hide();
          dialogContainer.find("#nested-selectboxs").hide();
          dialogContainer.find("#nestedEdit").hide();
          dialogContainer.find("#StatusFieldChoices").hide();
          dialogContainer.find("#statuschoices").empty();
          dialogContainer.find("#assetstatechoices").empty();

          // if(sourceData.field_type == 'default_requester'){
          //     manageFieldOptions(sourceField);
          //  }
          if(sourceData.field_type == "nested_field"){
            dialogContainer.find("#nestedContainer").show();
            dialogContainer.find("#NestedFieldLabels").show();
            dialogContainer.find("#nested-selectboxs").show();
            nestedTree.readData(sourceData.choices);
            dialogContainer.find("#nestedTextarea").val(nestedTree.toString());
            dialogContainer.find("#nest-category").html(nestedTree.getCategory()).trigger("change");
            sourceData.levels.each(function(item){
              dialogContainer.find("#agentlevel"+item.level+"label").val(unescapeHtml(item.label));
              if(formContainerSelector.toLowerCase().indexOf("ticket") != -1){
                dialogContainer.find("#customerslevel"+item.level+"label").val(item.label_in_portal);
              }
            });
          // }else if(sourceData.field_type == "default_status"){
          //   dialogContainer.find("#StatusFieldChoices").show();
          //   addStatusinDialog(sourceData.choices);
          }else if(sourceData.field_type == "default_asset_state"){
            dialogContainer.find("#AssetStateFieldChoices").show();
            addStatusinDialog(sourceData.choices);
          }else{
             sourceData.choices.each(function(item){
               addChoiceinDialog(item, dialogDOMMap.choices);
            });
          }
          
          dialogContainer.find("#NestedFieldLabels").toggle(sourceData.field_type == 'nested_field');
          dialogContainer.find("#FieldLabels").toggle(sourceData.field_type != 'nested_field');

          dialogDOMMap.required.attr("checked", sourceData.required);
          dialogDOMMap.required_for_closure.attr("checked", sourceData.required_for_closure);
          if(formContainerSelector.toLowerCase().indexOf("ticket") != -1){
            dialogDOMMap.visible_in_portal.attr("checked", sourceData.visible_in_portal);
            innerLevelExpand(dialogDOMMap.visible_in_portal.get(0));

            dialogDOMMap.editable_in_portal.attr("checked", sourceData.editable_in_portal);
            innerLevelExpand(dialogDOMMap.editable_in_portal.get(0));

            dialogDOMMap.required_in_portal.attr("checked", sourceData.required_in_portal);
          }
          dialogContainer.find("#AssetLookUpWrapper").hide();

          dialogContainer.find("#AgentMandatory").hide();
          //dialogContainer.find("#AgentMandatory").parent().parent().siblings("h3").hide();
          dialogContainer.find("#CustomerConditions").hide();
          dialogContainer.find("#req_field_options").show();
          dialogContainer.find("#agent_cc_field").show();
          dialogContainer.find("#AssetStateFieldChoices").hide();
          dialogContainer.find("#AssetStateFieldChoices #addchoice").hide();
              
          if(sourceData.field_type != "default_requester"){
             dialogContainer.find("#AgentMandatory").show();
             //dialogContainer.find("#AgentMandatory").parent().parent().siblings("h3").show();
             dialogContainer.find("#CustomerConditions").show();
             dialogContainer.find("#req_field_options").hide();
             dialogContainer.find("#agent_cc_field").hide();
          }

          if (/^default/.test(sourceData.field_type)){
             dialogDOMMap.label.attr("disabled", true);
             dialogDOMMap.label.addClass("disabled");
             dialogContainer.find('#DeleteField').hide();
          } else {
             dialogDOMMap.label.attr("disabled", false);
             dialogDOMMap.label.removeClass("disabled");
             dialogContainer.find('#DeleteField').show();
          }
          // if(!ci_enabled) {
          //   switch(sourceData.field_type){
          //     case 'custom_dropdown':
          //       dialogContainer.find("#DropFieldChoices #addchoice").show();
          //     case 'default_ticket_type':
          //       dialogContainer.find("#DropFieldChoices").show();
          //     break;
          //   }
          // } else {
            if(sourceData.field_type == "default_asset_state" || sourceData.field_type == "default_product" || sourceData.field_type == "default_health" )  {
              dialogDOMMap.required.attr("disabled", true);
              dialogDOMMap.required.addClass("disabled");
            } else  {
              dialogDOMMap.required.attr("disabled", false);
              dialogDOMMap.required.removeClass("disabled");
            }
            if(sourceData.field_type == "default_asset_state")  {
              dialogContainer.find("#AssetStateFieldChoices").show();
              dialogContainer.find("#AssetStateFieldChoices #addchoice").show();
              // dialogContainer.find(".customchoices fieldset .deleteChoice").remove();
              // dialogContainer.find(".customchoices fieldset .dropchoice input").prop("disabled",true);
            } else if((sourceData.col_type == 'dropdown' && sourceData.field_type != "nested_field") || 
                sourceData.field_type === "custom_dropdown" || sourceData.field_type === "custom_lookup") {
                  if(hasLookupAccess) {
                    var checkBoxSelector = "#custom_static"; // Default to custom_static
                    var showLookupWrapper = false;
                    var isFresh = jQuery(SourceField).data("fresh");

                    var dataSourceSelect = jQuery(dialogContainer).find("select.data-source");
                
                    if (isFresh) {
                      dataSourceSelect.prop("disabled", false);

                      // Default to the 1st valid option in dropdown
                      dataSourceSelect.each(function () {
                          jQuery(this).find("option:eq(1)").prop("selected", true).trigger("change");
                      });
                      showLookupWrapper = true; // Show lookup wrapper when fresh
                    } else if (sourceData.field_type === "custom_lookup") {
                        // If not fresh, check field type
                      dataSourceSelect.prop("disabled", !!sourceData.id);
                      checkBoxSelector = "#custom_dynamic"; // Only custom_dynamic for custom_lookup
                      var valueToSelect = sourceData.field_options && sourceData.field_options.data_source;
                      // Set selected value for lookup if applicable
                      if (valueToSelect) {
                        dataSourceSelect.val(valueToSelect).trigger("change");
                      }
                    }
                
                    // Set the appropriate checkbox
                    dialogContainer.find(checkBoxSelector).prop("checked", true);
                    dialogContainer.find(".lookup-wrapper.asset").toggle(showLookupWrapper);
                    dialogContainer.find("#AssetLookUpWrapper").show();
                
                    // Initialize lookup filter
                    var lookupFilterEditData = sourceData.field_options && sourceData.field_options.conditions || {};
                    FORM_FIELD_UTILS.initLookupFiter(dialogContainer, lookupFilterEditData, {}, { module: "asset" });
                
                    // Show/hide elements based on selection
                    var isCustomStaticChecked = dialogContainer.find("#custom_static").is(":checked");
                    dialogContainer.find("#DropFieldChoices, #DropFieldChoices #addchoice").toggle(isCustomStaticChecked);
                    dialogContainer.find(".lookup-source").toggle(!isCustomStaticChecked);
                  } else {
                    dialogContainer.find("#AssetLookUpWrapper").show();
                    dialogContainer.find("#DropFieldChoices #addchoice").show();
                    dialogContainer.find("#DropFieldChoices").show();
                  }
              }
            jQuery('select').select2("destroy");
            // Checking this way since dropdown field can be a default dropdown which we bundle out of the box for some asset type
            if(sourceData.col_type === "dropdown" && sourceData.field_type != "nested_field") {
                if(sourceData.field_options && sourceData.field_options.static_choices) {
                    dialogContainer.find("#DropFieldChoices").hide();
                    dialogContainer.find(".lookup-source").hide();
                    displayContainer.find('.lookup-wrapper').hide();
                } else {
                    dialogContainer.find("#DropFieldChoices").show();
                }
            }

          // }
      }catch(e){}
    }

    function manageFieldOptions(sourceField){
      sourceData = jQuery(sourceField).data("raw");
      jQuery.each(sourceData.field_options ,(function(item ,value){

             switch(item)
             {

                case 'portalcc':
                    dialogDOMMap.portalcc.attr("checked", value);
                    if (value){jQuery("#cc_to_option").show();}
                break;
                case 'portalcc_to':
                    dialogDOMMap.portalcc_to.filter('[value='+value+']').attr('checked', true);
                break;
              }

            }));
    }

    function setFieldOptions(sourceData) {
      var existingFieldOptions = sourceData.get('field_options');
      var fieldOptions = {};
      fieldOptions.data_source = $(dialogContainer).find("select.data-source").val();
      if(fieldOptions.data_source !== '1') {
        var $conditionCriteria = $(dialogContainer).find("select.data-source").closest('.lookup-source').find('#condition-criteria');
        fieldOptions.conditions = $conditionCriteria.conditionFilter({
          get_data: true,
          fieldsJSON: selectedFiltersList,
          meta_data: [],
          nestedLocations: ['location_id'],
          search_urls: FORM_FIELD_UTILS.dataSourcelinks,
          captureAutocompleteText: true,
          searchable_fields: FORM_FIELD_UTILS.autocompleteEnabled,
          unique_selection: true,
          ops_list: {
            'choicelist': ['is'],
            'nestedlist': ['is']
          }
        });
      }

			jQuery.extend(true, existingFieldOptions, fieldOptions);
			sourceData.set('field_options', fieldOptions);
		}

    function saveDataObj(){
       if(SourceField !== null){
          var sourceData = $H(jQuery(SourceField).data("raw")),
          _field_type = sourceData.get("field_type");

       // sourceData.set("name"                  , dialogDOMMap.label.val());
          sourceData.set("label"                 , escapeHtml(dialogDOMMap.label.val()));
          if(formContainerSelector.toLowerCase().indexOf("ticket") != -1){
            sourceData.set("label_in_portal"       , dialogDOMMap.label_in_portal.val());
            sourceData.set("visible_in_portal"     , dialogDOMMap.visible_in_portal.prop("checked"));
            sourceData.set("editable_in_portal"    , dialogDOMMap.editable_in_portal.prop("checked"));
            sourceData.set("required_in_portal"    , dialogDOMMap.required_in_portal.prop("checked"));
          }
          sourceData.set("description"           , dialogDOMMap.description.val());

          sourceData.set("required"              , dialogDOMMap.required.prop("checked"));
          sourceData.set("required_for_closure"  , dialogDOMMap.required_for_closure.prop("checked"));

           // if(_field_type == 'default_requester'){
           //  if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
           //    var field_options =  {
           //                           portalcc:   dialogDOMMap.portalcc.prop("checked"),
           //                           portalcc_to:       dialogDOMMap.portalcc_to.filter(':checked').val(),
           //                          };

           //    sourceData.set("field_options" , field_options);
           //    // Hard setting for requester field
           //    sourceData.set("visible_in_portal"     , true);
           //    sourceData.set("editable_in_portal"    , true);
           //    sourceData.set("required_in_portal"    , true);
           //  }
           //    sourceData.set("required"              , true);
           //    sourceData.set("required_for_closure"  , false);
           // }

          if(_field_type == 'nested_field'){
            setNestedFields(sourceData);
            sourceData.set("label", escapeHtml(dialogContainer.find("#agentlevel1label").val()));
            if(formContainerSelector.toLowerCase().indexOf("ticket") != -1){
              sourceData.set("label_in_portal", dialogContainer.find("#customerslabel").val());
            }
            sourceData.set("choices", nestedTree.toArray());
           }else if(_field_type == "default_asset_state"){
             sourceData.set("choices", getAllStateChoices());
          //   //console.log(getAllStatusChoices());
          }else if(['custom_dropdown', 'custom_lookup'].includes(_field_type)){   
            var isLookupChecked = dialogContainer.find("#custom_dynamic").prop("checked");
              if(isLookupChecked) {
                sourceData.set("field_type", 'custom_lookup');    
                sourceData.set("choices", []); 
                setFieldOptions(sourceData);     
              }  
              else {
                sourceData.set("choices", getAllChoices(dialogDOMMap.choices));
              }      
          }
          else{
            sourceData.set("choices", getAllChoices(dialogDOMMap.choices));
          }

          setAction(sourceData, "edit");

          constFieldDOM(sourceData.toObject(), jQuery(SourceField));
          //console.info(sourceData.fs_toJSON());
          jQuery(SourceField).data("fresh", false);
       }
    }


    function setNestedFields(sourceData){
        levels = sourceData.get("levels");
        action = (sourceData.get("level_three_present")) ? ((nestedTree.third_level) ? "edit" : "delete") : "create";

        if(levels.length < 2) levels.push({level:3});

        if(!sourceData.get("level_three_present") && !nestedTree.third_level)
          levels.pop();

        sourceData.set("levels", levels.map(function(item){
          var obj = {
              label           : dialogContainer.find("#agentlevel"+item.level+"label").val(),
              description     : '',
              level           : item.level,
              id              : (item.id || null),
              position        : 1,
              type            : 'dropdown',
              action          : (item.level == 3) ? action : "edit"
          };
          if(formContainerSelector.toLowerCase().indexOf("ticket") != -1)
               obj['label_in_portal'] = dialogContainer.find("#customerslevel"+item.level+"label").val()
          return obj;
        }));
    }

    propertiesContainer
       .submit(function(){ return false; })
       .validate({
          submitHandler: function(){
            saveDataObj();
            hideDialog();
          },
          rules: {
             choicelist: {
                "required":{
                   depends: function(element) {
                              dialogContainer.find("#ChoiceListValidation").val("");
                              if(dialogContainer.find("#AssetLookUpWrapper").css("display") == "block"){
                                  choiceValues = "";
                                  jQuery.each(dialogContainer.find("#AssetLookUpWrapper").find("input"), function(index, item){
                                     choiceValues += item.value;
                                  });
                                  return (jQuery.trim(choiceValues) == "");
                              }else{
                                 return false;
                              }
                           }
                }
            },
            customlabel: {
              "required":{
                depends: function(element){ return (dialogContainer.find("#FieldLabels").css("display") != "none") }
              }
            },
            customlabel_in_portal: {
              "required":{
                depends: function(element){ return (dialogContainer.find("#FieldLabels").css("display") != "none") }
              }
            },
            agentlabel: {
              "required":{
                depends: function(element){ return (dialogContainer.find("#NestedFieldLabels").css("display") != "none") }
              },
              "uniqueNames": true
            },
            // customerslabel: {
            //   "required":{
            //     depends: function(element){ return (dialogContainer.find("#NestedFieldLabels").css("display") != "none") }
            //   }
            // },
            agentlevel2label: {
              "required":{
                depends: function(element){ return (dialogContainer.find("#NestedFieldLabels").css("display") != "none") }
              },
              "uniqueNames": true
            },
            // customerslevel2label: {
            //   "required":{
            //     depends: function(element){ return (dialogContainer.find("#NestedFieldLabels").css("display") != "none") }
            //   }
            // },
            agentlevel3label: {
              "required":{
                depends: function(element){
                  return ((dialogContainer.find("#NestedFieldLabels").css("display") != "none") && nestedTree.third_level);
                }
              },
              "uniqueNames": true
            },
            // customerslevel3label: {
            //   "required":{
            //     depends: function(element){
            //       return ((dialogContainer.find("#NestedFieldLabels").css("display") != "none") && nestedTree.third_level);
            //     }
            //   }
            // },
            nestedTextarea: {
              "required": {
                depends: function(element){ return (dialogContainer.find("#NestedFieldLabels").css("display") != "none") }
              },
              "nestedTree": true
            }
          },

          messages: {
             choicelist: language.no_choice_message,
             agentlevel3label: {
              required: "Label required for 3rd level items"
             },
             customerslevel3label: {
              required: "Label required for 3rd level items"
             }
          },
          onkeyup: false,
          onclick: false
       });


    dialogContainer.on("change", "input", function(){
       var sourceData = $H(jQuery(SourceField).data("raw"));
       switch(this.name){
          case 'choice':
             sourceData.set("choices", getAllChoices(dialogDOMMap.choices));
          break;

          case 'customlabel':
             field_label = jQuery.trim(this.value);
             if(field_label === '') field_label = language.untitled;
             sourceData.set("label", field_label);
             if(formContainerSelector.toLowerCase().indexOf("ticket") != -1){
               sourceData.set("label_in_portal", field_label);
             }
             // dialogDOMMap.label_in_portal.attr("initial-value", field_label);
             this.value = field_label;
          break;

          case 'customlabel_in_portal':
             sourceData.set("label_in_portal", this.value);
             // dialogDOMMap.label_in_portal.attr("initial-value", this.value);
          break;
          case 'customdesc':
             sourceData.set("description", this.value);
          break;

          case 'agentrequired':
             sourceData.set("required", jQuery(this).attr("checked"));
          break;

          case 'agentclosure':
             sourceData.set("required_for_closure", jQuery(this).attr("checked"));
          break;

          case 'customervisible':
            if(formContainerSelector.toLowerCase().indexOf("ticket") != -1){
               sourceData.set("visible_in_portal", jQuery(this).attr("checked"));
               if (sourceData.get("visible_in_portal") === false){
                  sourceData.set("editable_in_portal", false);
                  sourceData.set("required_in_portal", false);
               }
             }
          break;

          case 'customereditable':
            if(formContainerSelector.toLowerCase().indexOf("ticket") != -1){
               sourceData.set("editable_in_portal", jQuery(this).attr("checked"));
               if (sourceData.get("editable_in_portal") === false)
                  sourceData.set("required_in_portal", false);
              }
          break;

          case 'customerrequired':
            if(formContainerSelector.toLowerCase().indexOf("ticket") != -1){
               sourceData.set("required_in_portal", jQuery(this).attr("checked"));
             }

          break;
          //For CC fields


       }
       setAction(sourceData, "edit");
       //constFieldDOM(sourceData.toObject(), jQuery(SourceField));
    });

    var deleteField = function(sourcefield){
       if (confirm(language.confirm_delete)) {
          var sourceData = jQuery(sourcefield).data("raw");
          if( sourceData.id === '' || sourceData.id === null){
             jQuery(sourcefield).remove();
          }else{
             sourceData.action = "delete";
             jQuery(sourcefield).hide();
          }
          hideDialog();
       }
    };

    dialogContainer.on('click', '#DeleteField', function(e){
       deleteField(SourceField);
    });

    showFieldDialog = function(element){
       DialogOnLoad(element);
       sourceData = jQuery(element).data("raw");
       offset       =  jQuery(element).offset();
       offset.left += (jQuery(element).width() - 50) ;
       offset.top  -= 50;
      formContainer.find("#update_submit").prop("disabled", true);
      dialogContainer.css("top", jQuery(document).scrollTop()+"px");

       if (dialogHidden) {
        jQuery(document).off("change", ".data-source").on("change", ".data-source", function (e) {
          var lookupFilterEditData = (sourceData.field_options && sourceData.field_options.conditions) || {};
          FORM_FIELD_UTILS.initLookupFiter(dialogContainer, lookupFilterEditData, {}, { module: "asset" });
        });
      
          dialogContainer
            .show()
            .css("visibility", "visible");
          
          jQuery('select.data-source').select2();

          dialogHidden = false;
       }
       else {
        jQuery('select.data-source').select2('destroy');
       }
       
    };

    displayContainer.on('click', 'li', function(e){
       showFieldDialog(this);
    });

    formContainer.find("#update_submit").click(function(ev){
       ev.preventDefault();
       var jsonData = getCustomFieldJson();
       var assetState = jsonData.find(function(d) {
        return d.field_type === 'default_asset_state';
       });
       if(assetState) {
         assetState.choices = assetState.choices.map(function(choice) {
          if(choice.is_default && assetStateNameMap[choice.state_id]) choice.name = assetStateNameMap[choice.state_id];
          return choice;
         });
       }
       formContainer.find("#field_values").val(jsonData.fs_toJSON());
        this.value = language.commit_msg;
        jQuery(this).prop("disabled", true);
       formContainer.trigger("submit");
    });
  }

/**
* @author venom
*/

function init(formContainer, dialogContainer, displayContainer, language, propertiesContainer, existingNames, dialogDOMMap, fieldFeed, options){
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
          _condition = (jQuery(element).closest('form').find("#agentlevel"+i+"label").val().fs_strip().toLowerCase() != jQuery(element).val().fs_strip().toLowerCase())
        });
      }
      return _condition;
    }, "Agent label should not be same as other two levels");

    // Map any document related actions here
    jQuery(document).keyup(function(e){
       if (e.keyCode == 27) { jQuery("#cancel-button").trigger("click"); } // Capturing ESC keypress event to make dialog hide after it becomes open
    });

    jQuery("input[rel="+options["mod"]+"status-companion]")
      .live({
        "keyup": function(ev){
          if(jQuery(this).data("companionEmpty")) jQuery(this).parent().parent().find("input[name=customer_display_name]").val(this.value);
        },
        "focus": function(ev){
          _entity = jQuery(this).parent().parent().find("input[name=customer_display_name]");
          jQuery(this).data("companionEmpty", (_entity && _entity.val() && _entity.val().fs_strip() === ""));
        }
    });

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
          dialogContainer.find("#nest-category").html(nestedTree.getCategory()).trigger("change");
          setTimeout(hideNestedTextarea(dialogContainer), 200);
    });
    dialogContainer.find("#nest-category").change(function(ev){
        dialogContainer.find("#nest-subcategory").html(nestedTree.getSubcategory(jQuery(this).children('option:selected').text())).trigger("change");
    });
    dialogContainer.find("#nest-subcategory").change(function(ev){
        dialogContainer.find("#nest-item").html(nestedTree.getItems(dialogContainer.find("#nest-category option:selected").text(), jQuery(this).children("option:selected").text()));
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
       if(jQuery(this).is(":checked"))
          dialogContainer.find("#cc_to_option").show();
       else
        dialogContainer.find("#cc_to_option").hide();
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
          case 'requester':
             dataItem.type = "text";
          break;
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
          case 'decimal':
             field.append('<input type="text" '+fieldAttr+' disabled="true" />');
             fieldContainer.append(label);
          break;
          case 'requester':
             field.append('<input type="text" '+fieldAttr+' disabled="true" />');
             if(formContainer.selector.toLowerCase().indexOf("ticket") != -1)
              field.append('<span>&nbsp;<a href="#" class="underline">Add cc</a></span>');
             fieldContainer.append(label);
          break;

          case 'checkbox':
             field.append('<input type="checkbox" disabled="true" '+ fieldAttr +' />' + dataItem.label );
          break;

          case 'dropdown':
          case 'dropdown_blank':
          case 'hidden':
            if(dataItem.field_type == "nested_field"){
             nestedTree = new NestedField(dataItem.choices);
             category = jQuery("<select disabled='disabled' />").append(nestedTree.getCategory());
             fieldContainer.append(label).append(category);
            }else{
              if(dataItem.field_type == "default_status"){
                dataItem.choices.each(function(item){
                  field.append("<option value=" + item.status_id + ">" + escapeHtml(item.name) + "</option>");
                });
              }else if(dataItem.field_type == "default_ticket_type"){
                if(options["type_visibility"] && type_removed == false){
                  jQuery(dataItem.choices).each(function(ci, choice){
                    field.append("<option value=" + choice[1] + ">" + choice[0] + "</option>");
                  });
                }
              }else if(dataItem.field_type != "default_source"){
                jQuery(dataItem.choices).each(function(ci, choice){
                  field.append("<option value=" + choice[choice.size()-1] + ">" + choice[0] + "</option>");
                });
              }
             field.wrapInner("<select "+fieldAttr+" disabled='true' />");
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
            field.append('<div class="date_time_box"><input class="datepair date hasDatepicker valid" size="30" type="text" disabled="true" placeholder="'+placeholder+'" /><input class="datepair time ui-timepicker-input" size="30" type="text" disabled="true" placeholder="HH:MM" autocomplete="off"></div>');
            fieldContainer.append(label);
            break;
       }

       var cls = (dataItem.field_type == "nested_field")?"nestedfield":(dataItem.dom_type);

       if(dataItem.field_type == "default_ticket_type" && type_removed)
        cls = "hidden"
       
       fieldContainer.addClass(cls).append(field);
       if(dataItem.field_type == "default_ticket_type" && cls != "hidden"){
          fieldContainer.mouseenter(function(){
              if(fieldContainer.find('#typeCheck').length == 0)
              {
                  fieldContainer.addClass("ticket_type").prepend("<a id='typeCheck'>Remove<i class='icon-minus-circle2'></i></a>");   
              }
              else
              {
                  fieldContainer.addClass("ticket_type").find('#typeCheck').show();
              }
          }).mouseleave(function(){
              fieldContainer.removeClass('ticket_type').find('#typeCheck').hide();
          });
       }
       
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
          freshField.levels = [{level: 2},{level: 3}];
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
        var a = "<h3 class='field_header'> "+dataItem.label+" Properties "+"</h3>";
        if(arg.length != index+1) {
          a += "<ul class='accordion prop_info'>" + dataItem.label + " Properties will be display's here</ul>";
        } else  {
          a += "<ul class='accordion ui-form prop_info drgndrp_form_wrap' id='ci_type'> </ul>";
        }
        displayContainer.append(a);
        // console.log(dataItem.citypefield);
        if(dataItem.citypefield.length == 0)  {
          jQuery("#ci_type").append('<p class="drgndrp_label_txt">'+ <%=I18n.t("js_translations.catalog.items.drag_drop_custom_field") %> +'</p>');
        } else if(arg.length == index+1) {
          feedJsonForm(dataItem.citypefield, jQuery("#ci_type"));
        }
      });
    }

    function feedJsonForm(formInput,arg){
       jQuery(formInput).each(function(index, dataItem){
          //console.log(dataItem)
          var dom = constFieldDOM(dataItem);
          arg.append(dom);
       });
    }

    // if(!ci_enabled) {
      feedJsonForm(fieldFeed,displayContainer);
    // } else  {
    //   feedCiFieldJsonForm(fieldFeed);
    // }

    // jQuery(document).ready(function(){
    //   jQuery('.accordion').children('li').hide();
    //   jQuery('.accordion').last().children('li').show();
    //   jQuery('.accordion').last().prev().children().html('-');
    // });

    var _sortable;
    if(displayContainer.children("ul").size() > 0){
      _sortable = jQuery("ul#custom_ci_type_field_form > ul:last");
    }else{
      _sortable = displayContainer;
    }

    jQuery("#custom_fields li")
       .draggable({
          connectToSortable: ""+_sortable.selector,
          helper: "clone",
          stack:  "#custom_fields li",
          revert: "invalid"
      });

    _sortable
       .sortable({
          revert: true,
          start: function(ev, ui) {
                   saveDataObj();
                 },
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
       if (data[0] == "Incident" || window.isRequestType(data[0])){
        _element.attr("disabled", true);
        jQuery("#DropFieldChoices #addchoice").hide();
       }
       var inputData =      _element
                            .val(unescapeHtml(data[0]))
                            .attr("data_id", data[data.size()-1])
                            .change(function(){jQuery("#ChoiceListValidation").next("label").hide();});
       var dropSpan  = jQuery("<span class='dropchoice' />").append(inputData);
       var _field = jQuery("<fieldset />")
                          .append("<span class='sort_handle' />")
      if (!(data[0] == "Incident" || window.isRequestType(data[0]))){
       _field.append("<i class=\"rounded-minus-icon delete deleteChoice\"></i>")
      }else{
       _field.append('<img />')
      }
        _field
          .append(dropSpan)
          .appendTo(dom);
    }

    function addStatusinDialog(_data){
      _template = dialogContainer.find("#"+options["mod"]+"statusTemplate").template();
      if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
        _data = _data || [{ status_id : 0, name : "", customer_display_name : "", stop_sla_timer : false, choice_enabled: true, new_added_choice: true }]; 
      }
      else{
        _data = _data || [{ status_id : 0, name : "" }]
      }
      _data.each(function(item){
        jQuery.tmpl( _template, item ).appendTo( (item.deleted) ? ("#"+ options["mod"] + "statuschoicesdeleted") : ("#" + options["mod"] + "statuschoices") );
      });

    }

    function getAllStatusChoices(){
      var allstatus = [];
      jQuery.each(dialogContainer.find("#" + options["mod"] +"statuschoices fieldset"), function(i, item){
        var _status = $H();
        jQuery.each(jQuery(item).find("input"), function(_i, _item){
          _value = escapeHtml(_item.value);
          if(_item.type == "checkbox")
            _value = (jQuery(_item).prop("checked"));

          if(_item.name == "status_id")
            _value = parseInt(_item.value);

          if(_item.name == "customer_display_name")
           _value = escapeHtml(_item.value || jQuery(_item).parent().parent().find("input[name=name]").val());
         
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

          if(jQuery.trim(temp[0]) !== '' && input_box.attr("data-deleted") != "true") choices.push(temp);
       });
       return choices;
    }

    function getAllChoicesAsHash(dom){      
         var choices = $A(),
             index   = 1;      
         dom.find('fieldset').each(function(choiceset){
            var temp        = {},
                input_box   = jQuery(this).find("span.dropchoice input");
                
            temp["value"]     = escapeHtml(input_box.val());
            if(input_box.attr("data-deleted") != "true") temp["position"]  = index++;
            if(input_box.attr("data_id") > 0) temp["id"]     = input_box.attr("data_id");
            if(input_box.attr("data-deleted") == "true") temp["_destroy"] = true;
                
            if(jQuery.trim(temp["value"]) !== '') choices.push(temp);
         });
         return choices;
      }

    dialogContainer.find("#DropFieldChoices .deleteChoice").die();
    dialogContainer.find("#DropFieldChoices .deleteChoice")
       .live('click', function(){
                        if(jQuery(this).parent().siblings().size() !== 0) {
                          jQuery(jQuery(this).siblings()[1]).children().attr("data-deleted",true);
                          jQuery(this).parent().hide();
                          saveAllChoices();
                        }
                      });
    dialogContainer.find("#"+ options["mod"] +"statuschoices .deleteChoice").die();
    dialogContainer.find("#"+ options["mod"] +"statuschoices .deleteChoice")
       .live('click', function(){
                        if(jQuery(this).hasClass('disabled')) return;
                          jQuery(this)
                            .parent()
                            .hide()
                            .find("input[name=deleted]")
                            .prop("checked", true);
                      });

    dialogContainer.find("#addchoice").unbind("click");
    dialogContainer.find("#addchoice")
       .on('click', function(){
                         addChoiceinDialog();
                      });

    dialogContainer.find("#addstatus").die();
    dialogContainer.find("#addstatus")
      .live("click", function(){
        addStatusinDialog();
      });

    function saveAllChoices(){
       var sourceData = $H(jQuery(SourceField).data("raw"));
           sourceData.set("choices", getAllChoices(dialogDOMMap.choices));
           setAction(sourceData, "edit");
       constFieldDOM(sourceData.toObject(), jQuery(SourceField));
    }

    function hideDialog(){
       jQuery("#field_overlay").remove();
       jQuery(".nav_right").css("z-index","10");
       checkFieldCount();
       dialogContainer.validate().resetForm();
       dialogContainer.css({"visibility":"hidden"});
       dialogContainer.find("#nestedTextarea").prop("rows", 6);
       formContainer.find("#SaveForm, #update_submit").prop("disabled", false);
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
      if (jQuery("#ci_type p").size() == 0 ) { jQuery("#ci_type").append('<p>'+ <%=I18n.t("js_translations.catalog.items.drag_drop_custom_field") %> +'</p>'); }
      (jQuery("#ci_type").children('li:visible').size() > 0) ? jQuery("#ci_type p").hide() : jQuery("#ci_type p").show();
    }

    function DialogOnLoad(sourceField){
      jQuery('<div></div>', {
          id: 'field_overlay'
        }).appendTo(dialogContainer);
      jQuery("#field_overlay").addClass("modal-backdrop fade in");
      jQuery("#field_overlay").css("height", jQuery(window).height());
      jQuery(".nav_right").css("z-index","1");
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
          if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
            dialogDOMMap.label_in_portal.val(unescapeHtml(sourceData.label_in_portal));
          }
          // console.log(sourceData.field_type)
          dialogDOMMap.description.val(sourceData.description);

          dialogContainer.find("label.overlabel").overlabel();

          dialogDOMMap.choices.empty();
          dialogContainer.find("#nestedContainer").hide();
          dialogContainer.find("#nested-selectboxs").hide();
          dialogContainer.find("#nestedEdit").hide();
          dialogContainer.find("#"+options["mod"]+"StatusFieldChoices").hide();
          dialogContainer.find("#" + options["mod"] + "statuschoices").empty();

          if(sourceData.field_type == 'default_requester' && formContainer.selector.toLowerCase().indexOf("ticket") != -1){
              manageFieldOptions(sourceField);
           }

          if(sourceData.field_type == "nested_field"){
            dialogContainer.find("#nestedContainer").show();
            dialogContainer.find("#NestedFieldLabels").show();
            dialogContainer.find("#nested-selectboxs").show();
            nestedTree.readData(sourceData.choices);
            dialogContainer.find("#nestedTextarea").val(nestedTree.toString());
            dialogContainer.find("#nest-category").html(nestedTree.getCategory()).trigger("change");
            sourceData.levels.each(function(item){
              item.label ? dialogContainer.find("#agentlevel"+item.level+"label").val(unescapeHtml(item.label)):dialogContainer.find("#agentlevel"+item.level+"label").val(item.label);
              if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
                item.label_in_portal ? dialogContainer.find("#customerslevel"+item.level+"label").val(unescapeHtml(item.label_in_portal)):dialogContainer.find("#customerslevel"+item.level+"label").val(item.label_in_portal);
              }
            });
          }else if(sourceData.field_type == "default_status"){
            dialogContainer.find("#"+options["mod"]+"StatusFieldChoices").show();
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
          if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
            dialogDOMMap.visible_in_portal.attr("checked", sourceData.visible_in_portal);
            innerLevelExpand(dialogDOMMap.visible_in_portal.get(0));

            dialogDOMMap.editable_in_portal.attr("checked", sourceData.editable_in_portal);
            innerLevelExpand(dialogDOMMap.editable_in_portal.get(0));

            dialogDOMMap.required_in_portal.attr("checked", sourceData.required_in_portal);
          }
          dialogContainer.find("#DropFieldChoices").hide();
          dialogContainer.find("#AgentMandatory").hide();
          dialogContainer.find("#CustomerConditions").hide();
          dialogContainer.find("#req_field_options").show();
          dialogContainer.find("#agent_cc_field").show();
          if(formContainer.selector.toLowerCase().indexOf("ticket") == -1)
            dialogContainer.find('#AgentMandatory').parentsUntil('.ctrlHolder').parent().hide();

          if(sourceData.field_type != "default_requester"){
             dialogContainer.find("#AgentMandatory").show();
             dialogContainer.find("#CustomerConditions").show();
             //Hiding AttachCI checkbox here. Reason : Once it is set as visible inside the following 'if' condition, all other elements will also show this option in their modal window. 
             dialogContainer.find("#attachci").hide();
             if (sourceData.field_type == "default_description")
             {
                //Showing Allow Requesters to attach assets option
                dialogContainer.find("#attachci").find('label').attr('class','checkbox')
                dialogContainer.find("#attachci").find('input').prop('disabled',false);
                if(options["attach_ci_visibility"])
                {
                  dialogContainer.find("#attachci").find('input').prop('checked',true);
                }
                else
                {
                  dialogContainer.find("#attachci").find('input').prop('checked',false);

                }


                dialogContainer.find("#attachci").show();

             }
             dialogContainer.find("#req_field_options").hide();
             dialogContainer.find("#agent_cc_field").hide();
             dialogContainer.find('#AgentMandatory').parentsUntil('.ctrlHolder').parent().show();
          }

         
          if (/^default/.test(sourceData.field_type)){
             dialogDOMMap.label.attr("disabled", true);
             dialogDOMMap.label.addClass("disabled");
             dialogContainer.find('#DeleteField').hide();
          } else {
             dialogContainer.find('#DeleteField').show();
             dialogDOMMap.label.attr("disabled", false);
             dialogDOMMap.label.removeClass("disabled");
          }
          // if(!ci_enabled) {
            switch(sourceData.field_type){
              case 'custom_dropdown':
                dialogContainer.find("#DropFieldChoices").show();
                dialogContainer.find("#DropFieldChoices #addchoice").show();
                break;
              case 'default_ticket_type':
                dialogContainer.find("#DropFieldChoices").hide();
                break;
            }
          // } else {
          //   if(sourceData.field_type == "default_asset_state" || sourceData.field_type == "default_product")  {
          //     dialogDOMMap.required.attr("disabled", true);
          //     dialogDOMMap.required.addClass("disabled");
          //   } else  {
          //     dialogDOMMap.required.attr("disabled", false);
          //     dialogDOMMap.required.removeClass("disabled");
          //   }
          //   if(sourceData.field_type == "default_asset_state")  {
          //     dialogContainer.find("#DropFieldChoices").show();
          //     dialogContainer.find("#DropFieldChoices #addchoice").hide();
          //     dialogContainer.find(".customchoices fieldset .deleteChoice").remove();
          //     dialogContainer.find(".customchoices fieldset .dropchoice input").prop("disabled",true);
          //   } else if((sourceData.col_type == 'dropdown' && sourceData.field_type != "nested_field") ||
          //       sourceData.field_type == "custom_dropdown") {
          //       dialogContainer.find("#DropFieldChoices #addchoice").show();
          //       dialogContainer.find("#DropFieldChoices").show();
          //   }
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
                    else{jQuery("#cc_to_option").hide();}
                break;
                case 'portalcc_to':
                    dialogDOMMap.portalcc_to.filter('[value='+value+']').attr('checked', true);
                break;
              }

            }));
    }

    function saveDataObj(){
       if(SourceField !== null){
          var sourceData = $H(jQuery(SourceField).data("raw")),
              _field_type = sourceData.get("field_type");
       // sourceData.set("name"                  , dialogDOMMap.label.val());
          sourceData.set("label"                 , escapeHtml(dialogDOMMap.label.val()));
          if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
            sourceData.set("label_in_portal"       , escapeHtml(dialogDOMMap.label_in_portal.val()));
            sourceData.set("visible_in_portal"     , dialogDOMMap.visible_in_portal.prop("checked"));
            sourceData.set("editable_in_portal"    , dialogDOMMap.editable_in_portal.prop("checked"));
            sourceData.set("required_in_portal"    , dialogDOMMap.required_in_portal.prop("checked"));
            //add here
            sourceData.set("attach_ci_visible"     , dialogDOMMap.attach_ci_visible.prop("checked"));
            //setting attach_ci_visibility value when it changes.
            options["attach_ci_visibility"] = dialogDOMMap.attach_ci_visible.prop("checked");
          }
          sourceData.set("description"           , dialogDOMMap.description.val());
          
          sourceData.set("required"              , dialogDOMMap.required.prop("checked"));
          sourceData.set("required_for_closure"  , dialogDOMMap.required_for_closure.prop("checked"));

           if(_field_type == 'default_requester'){
            if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
              var field_options =  {
                                     portalcc:   dialogDOMMap.portalcc.prop("checked"),
                                     portalcc_to:       dialogDOMMap.portalcc_to.filter(':checked').val(),
                                    };

              sourceData.set("field_options" , field_options);
              // Hard setting for requester field
              sourceData.set("visible_in_portal"     , true);
              sourceData.set("editable_in_portal"    , true);
              sourceData.set("required_in_portal"    , true);
            }
              sourceData.set("required"              , true);
              sourceData.set("required_for_closure"  , false);
           }

          if(_field_type == 'nested_field'){
            setNestedFields(sourceData);
            sourceData.set("label", escapeHtml(dialogContainer.find("#agentlevel1label").val()));
            if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
              sourceData.set("label_in_portal", escapeHtml(dialogContainer.find("#customerslabel").val()));
            }
            sourceData.set("choices", nestedTree.toArray());
          }else if(_field_type == "default_status"){
            sourceData.set("choices", getAllStatusChoices());
            //console.log(getAllStatusChoices());
          }
          else if(_field_type == "custom_dropdown"){
            sourceData.set("choices", getAllChoices(dialogDOMMap.choices));
            sourceData.set("picklist_values_attributes",getAllChoicesAsHash(dialogDOMMap.choices));
          }
          else{
            sourceData.set("choices", getAllChoices(dialogDOMMap.choices));
          }
          if(sourceData.get('action') != "delete")
            setAction(sourceData, "edit");

          constFieldDOM(sourceData.toObject(), jQuery(SourceField));
          //console.info(sourceData.fs_toJSON());
          jQuery(SourceField).data("fresh", false);
       }
    }


    function setNestedFields(sourceData){
        levels = sourceData.get("levels");
        action = (sourceData.get("level_three_present")) ? ((nestedTree.third_level) ? "edit" : "delete") : "create";

        if(levels.size() < 2) levels.push({level:3});

        if(!sourceData.get("level_three_present") && !nestedTree.third_level)
          levels.pop();

        sourceData.set("levels", levels.map(function(item){
          var obj = {
              label           : escapeHtml(dialogContainer.find("#agentlevel"+item.level+"label").val()),
              description     : '',
              level           : item.level,
              id              : (item.id || null),
              position        : 1,
              type            : 'dropdown',
              action          : (item.level == 3) ? action : "edit"
          };
          if(formContainer.selector.toLowerCase().indexOf("ticket") != -1)
               obj['label_in_portal'] = escapeHtml(dialogContainer.find("#customerslevel"+item.level+"label").val())
          return obj;
        }));
    }

    propertiesContainer
       .submit(function(){ return false; })
       .validate({
          submitHandler: function(){
            saveDataObj();
            existingNames.push(dialogContainer.find("input[name=customlabel]").val().toLowerCase().replace(/ /g, '_'));
            hideDialog();
          },
          rules: {
             choicelist: {
                "required":{
                   depends: function(element) {
                              dialogContainer.find("#ChoiceListValidation").val("");
                              if(dialogContainer.find("#DropFieldChoices").css("display") == "block"){
                                  choiceValues = "";
                                  jQuery.each(dialogContainer.find("#DropFieldChoices").find("input"), function(index, item){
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
            customerslabel: {
              "required":{
                depends: function(element){ return (dialogContainer.find("#NestedFieldLabels").css("display") != "none") }
              }
            },
            agentlevel2label: {
              "required":{
                depends: function(element){ return (dialogContainer.find("#NestedFieldLabels").css("display") != "none") }
              },
              "uniqueNames": true
            },
            customerslevel2label: {
              "required":{
                depends: function(element){ return (dialogContainer.find("#NestedFieldLabels").css("display") != "none") }
              }
            },
            agentlevel3label: {
              "required":{
                depends: function(element){
                  return ((dialogContainer.find("#NestedFieldLabels").css("display") != "none") && nestedTree.third_level);
                }
              },
              "uniqueNames": true
            },
            customerslevel3label: {
              "required":{
                depends: function(element){
                  return ((dialogContainer.find("#NestedFieldLabels").css("display") != "none") && nestedTree.third_level);
                }
              }
            },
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


    dialogContainer.find("input").live("change", function(){
       var sourceData = $H(jQuery(SourceField).data("raw"));
       switch(this.name){
          case 'choice':
             sourceData.set("choices", getAllChoices(dialogDOMMap.choices));
          break;

          case 'customlabel':
             field_label = jQuery.trim(this.value);
             if(field_label === '') field_label = language.untitled;
             sourceData.set("label", field_label);
             if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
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
            if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
               sourceData.set("visible_in_portal", jQuery(this).attr("checked"));
               if (sourceData.get("visible_in_portal") === false){
                  sourceData.set("editable_in_portal", false);
                  sourceData.set("required_in_portal", false);
               }
             }
          break;

          case 'customereditable':
            if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
               sourceData.set("editable_in_portal", jQuery(this).attr("checked"));
               if (sourceData.get("editable_in_portal") === false)
                  sourceData.set("required_in_portal", false);
              }
          break;

          case 'customerrequired':
            if(formContainer.selector.toLowerCase().indexOf("ticket") != -1){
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
    dialogContainer.find("#DeleteField").die();
    dialogContainer.find("#DeleteField").live("click", function(e){
       deleteField(SourceField);
    });

    dialogContainer.draggable();

    showFieldDialog = function(element){
      if(jQuery(element).closest("div.parent_ci_type").size() == 0){
       DialogOnLoad(element);
       offset       =  jQuery(element).offset();
       offset.left += (jQuery(element).width() - 50) ;
       offset.top  -= 50;

       // jQuery("#CustomFieldsDialog")
       //    .position({
       //       my:"left center",
       //       at:"center center",
       //       of: element,
       //       collision: "fit fit",
       //       offset: "-50 -100"
       //    });
      formContainer.find("#SaveForm, #update_submit").prop("disabled", true);
      dialogContainer.css("top", jQuery(document).scrollTop()+"px");

       if (dialogHidden) {
          dialogContainer
            .show()
            .css("visibility", "visible");

          dialogHidden = false;
       }
       }else{
        return false;
      }
    };
    displayContainer.find("li").die();
    displayContainer.find("li").live("click", function(e){
       showFieldDialog(this);
    });

    formContainer.find("#SaveForm, #update_submit").click(function(ev){
       ev.preventDefault();
       var jsonData = getCustomFieldJson();
      //console.log(jsonData);
       formContainer.find("#field_values").val(jsonData.fs_toJSON());
        this.value = jQuery(this).data("commit");
        jQuery(this).prop("disabled", true);
       formContainer.trigger("submit");
       //console.log(this);
       //console.log(jsonData.fs_toJSON());
       //return false;
    });
  }

  jQuery("#typeCheck").live('click', function(e){
    var link = this;
    e.stopPropagation();
    jQuery("#type_confirm").dialog({
      resizable: false,
      height:150,
      modal: true,
      buttons: {
          Cancel : {
            text : "Cancel",
            "class": "btn",
            click: function(){
              jQuery(this).dialog("close");
            }
          },
          Remove: {
            text : "Remove",
            "class":"btn btn-primary",
            click:function() {
                var self = this;
                jQuery.ajax({
                  type: "put",
                  url: "/itil/templates/hide_ticket_type",
                  success: function(){
                    type_removed = true;
                    jQuery(self).dialog("close");
                    jQuery(link).parents('.dropdown').remove();
                  }
                });
            }
          }
      }
    });
  });
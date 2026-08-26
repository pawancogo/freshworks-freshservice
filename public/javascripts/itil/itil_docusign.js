!function($) {
  $(document).ready(function(){
        window.cacheArray = [];
        var DocuSign = (function(){
            var helperObj = {
              domSize: 0,
              ruleElement : '#RuleList',
              fieldsetElement : '#RuleList fieldset',
              fieldsetLastEle : '#RuleList fieldset:last',
              formId : '#docusignForm',
              docusign_submit : "#docusign-submit",
              ci_attachment: ".contract_show.attachments-wrap ul.attachment_list li.attachment a.delete",
              cloud_attachment : ".contract_show .attachment_list li[id*='helpdesk_cloud_file_']:visible",
              choices_array : [],
              getContainer : function(value,val_obj){
                  var inner = $("<div class='controls' />");
                  var select = $('<select>').attr({'placeholder': DOCUSIGN_PLACEHOLDERS["action"], name: "action_" + this.domSize, "class":"required"});
                  var name_input = $('<div>').append($('<input>').attr({type:"text", placeholder: DOCUSIGN_PLACEHOLDERS["name"], name: "name_" + this.domSize, "class":"required"}));
                  name_input.append($('<div>').attr({"class": "autocomplete"}));
                  var mail_input = $('<div>').append($('<input>').attr({type:"text", placeholder: DOCUSIGN_PLACEHOLDERS["email"], name: "email_" + this.domSize, "class":"required email"}));
                  if(val_obj){
                      name_input.find("input").attr("value", val_obj.name);
                      mail_input.find("input").attr("value", val_obj.mail);
                  }
                  mail_input.append($('<div>').attr({"class": "autocomplete"}));
                  name_input.append($("<i class='ficon-search'>"));
                  mail_input.append($("<i class='ficon-search'>"));
                  $(DOCUSIGN_KEYS).each(function(index, item){
                      select.append($('<option>').val(item[0]).text(item[1]));    
                  });
                  inner.append($('<div>').append(name_input)).append($('<div>').append(mail_input)).append($('<div>').append(select));
                  var outer = $("<fieldset />")
                          .append("<input type='hidden' name='filter' value='start' />")
                          .append("<i class='rounded-minus-icon delete'></i>")
                          .append("<span class='sort_handle'></span>")
                          .append("<input type='text' value ='"+ ($('#signing_order').prop('checked') ? value : "1") + "' name=order_" + this.domSize  + " />")
                          .append(inner)
                          .append("<input type='hidden' name='filter' value='end' />");
                  setTimeout(function(){
                    select.select2({minimumResultsForSearch: 10});
                  }, 0);
                  return outer;
              },
              addDOM : function(val_obj){
                this.domSize++;
                inputVal = this.domSize;
                return this.getContainer(inputVal,val_obj);
              },
              resetOrder: function(){
                $(this.fieldsetElement).each(function(index, item){
                    $(item).find(">input[type='text']").prop("defaultValue", index + 1);
                    $(item).find(">input[type='text']").val(index + 1 );
                });
              },
              attachBlurEvents: function(){
                var self = this;
                var inputElements = this.fieldsetElement + ">input[type='text']";
                $(document).on("blur", inputElements, function(event){
                  var current_val = parseInt($(this).val());
                  var prev_val = parseInt($(this).parent().prev().find("input[type='text']:first").val());
                  var next_val = parseInt($(this).parent().next().find("input[type='text']:first").val());
                  var final_val;
                  if(current_val <=0 || isNaN(current_val)){
                    if(isNaN(prev_val))
                      final_val = 1;
                    else
                      final_val = event.target.defaultValue;
                  }
                  else if(current_val < self.domSize)
                    final_val = current_val;
                  else
                    final_val = self.domSize;
                  $(this).attr("value", final_val);
                  event.stopImmediatePropagation();
                })
              },
              removeDOM : function(item){                           
                if(this.domSize > 1)
                {
                  $(item).parent().remove();
                  this.domSize--;
                }
              },
              invokePageLevelFns : function(){
                var self = this, validator_opts = $('#docusignForm').data('validator').settings;
                $('#docusign_users .attachment_list input[type="checkbox"]').off('change');
                $('#docusign_users .attachment_list input[type="checkbox"]').on("change", function(){
                    if($(this).is(":checked"))
                      $(this).next().addClass('brdr-blue');
                    else
                      $(this).next().removeClass('brdr-blue');
                });
                $('#signing_order').off('change');
                $('#signing_order').change(function(){ 
                  if($(this).is(":checked")){
                    $(this).attr("value", true);
                    $(self.ruleElement).addClass("SigningOrder");
                    self.resetOrder();
                  }
                  else{
                    $(this).attr("value", false);
                    $(self.ruleElement).removeClass("SigningOrder");
                    $(self.fieldsetElement).find(">input[type='text']").val('1');
                  }
                });
                
                validator_opts.errorPlacement = function(error, element){
                  var name = element.attr('name');
                  if(name.indexOf("name") != -1 || name.indexOf("email") != -1){
                    element.parent().parent().append(error);
                  }
                  else if(name.indexOf("action") != -1){
                    error.insertAfter(element);
                  }
                  else{
                    error.insertAfter(element.parent());
                  }
                }
              },
              attachAutocompleteEvents : function(fieldsetEle){
                var self = this;
                var ele = fieldsetEle || self.fieldsetElement;

                $(ele).each(function(index, item){
                    var name_ele = $(item).find('.controls>div>div input[name*="name"]');
                    var auto_name_ele = name_ele.next();
                    var email_ele = $(item).find('[name*="email"]');
                    var auto_email_ele = email_ele.next();

                    function name_lookup(searchString, callback) { 
                      new Ajax.Request('/search/autocomplete/requesters?q='+encodeURIComponent(searchString),
                      {
                        method:'GET',
                        onSuccess:  function(response) {
                            var choices = $A();
                            self.choices_array = [];
                            response.responseJSON.results
                              .each(function(item){
                                choices.push(item.details);
                              });
                            $.merge(self.choices_array,response.responseJSON.results);
                            callback(choices);  
                          }
                      });
                    }
                    function mail_lookup(searchString, callback) { 
                      new Ajax.Request('/search/autocomplete/requesters?q='+encodeURIComponent(searchString),
                      {
                        method:'GET',
                        onSuccess:  function(response) {
                            var choices = $A();
                            self.choices_array = [];
                            response.responseJSON.results
                              .each(function(item){
                                choices.push(item.email);
                              });
                            $.merge(self.choices_array,response.responseJSON.results);
                            callback(choices);   
                          }
                      });
                    }
                    var cachedBackend = new Autocompleter.Cache(name_lookup, {choices: 20});              
                    var cachedLookup = cachedBackend.lookup.bind(cachedBackend);
                    var cachedMailBackend = new Autocompleter.Cache(mail_lookup, {choices: 20});              
                    var cachedMailLookup = cachedBackend.lookup.bind(cachedMailBackend);
                    new Autocompleter.Json( $(name_ele)[0], $(auto_name_ele)[0], cachedLookup,{ 
                      afterUpdateElement: function(element, choice){
                        var mail_element = $(element).parent().parent().next().find("input[type='text']");
                        var filtered_val;
                        var index_len = element.value.indexOf("<");
                        self.choices_array.each(function(item){
                          if(element.value.substring(0, index_len -1 ) == item.value){
                            $(element).val(item.value);
                            filtered_val = item.email;
                          }
                        });
                        if(filtered_val){
                          mail_element.val(filtered_val);
                          mail_element.blur();
                        }
                      }
                    });
                    new Autocompleter.Json( $(email_ele)[0], $(auto_email_ele)[0], cachedMailLookup,{ 
                      afterUpdateElement: function(element, choice){
                        var name_element = $(element).parent().parent().prev().find("input[type='text']");
                        var filtered_val;
                        self.choices_array.each(function(item){
                          if(element.value == item.email){
                            filtered_val = item.value;
                          }
                        });
                        if(filtered_val){
                          name_element.val(filtered_val);
                          name_element.blur();
                          $(element).blur();
                        }
                      }
                    });
                }); 
              },
              attachSortableEvents : function(){
                $(this.ruleElement).sortable({ 
                  items: "fieldset", containment: "parent", tolerance: "pointer", handle:"span.sort_handle",
                  stop: function(event, obj){
                    var self = this, value;
                    var str = ">input[type='text']";
                    var prev_val = parseInt($(obj.item).prev().find(str).val());
                    var next_val   = parseInt($(obj.item).next().find(str).val());
                    
                    if(isNaN(prev_val))
                      value = next_val;
                    else 
                      value = prev_val;
                    $(obj.item).find(str).attr("value", value);
                  }
                });
              },
              get_filter_list: function(){
                var serialArray = $(this.formId).serializeArray(),
                  serialHash    = $H(),
                  setValue    = [],
                    tempConstruct = $H(),
                    flag         = false;

                serialArray.each(function(item){                   
                  if(item.name == "filter" || flag){
                    if(!serialHash.get(name)) 
                      serialHash.set(name, $A()); 
                      
                    if(item.value == 'start'){
                      tempConstruct = $H();
                      flag = true;
                    }
                    else if (item.value == 'end'){
                      if(tempConstruct.size())
                        serialHash.get(name).push(tempConstruct.toObject());
                      flag = false;
                    }
                    else if(item.value != -1){ 
                      split_words = item.name.match(/(.*)\[(.*)\]/m)

                      if(split_words!=null){
                        hash_name = split_words[1]
                        hash_key = split_words[2]
                        currentHash = tempConstruct.get(hash_name) || {}
                        currentHash[hash_key] = item.value
                        tempConstruct.set(hash_name, currentHash)
                      }
                      else{
                        tempConstruct.set(item.name, item.value);
                      }
                    }
                  }
                });
                var current_filter = [],
                    save_data     = [];
                current_filter = serialHash.get(name);

                if( current_filter && current_filter.length != 0 )
                  $("#filter_data").val(current_filter.fs_toJSON());
              },
              attachFormSubmit : function(){
                var self = this;
                $('#docusignForm').submit(function(){
                    self.get_filter_list();
                });
              },
              modify_attach_btn : function(_dom){
                var attach_id = $(_dom).parents('li.attachment').attr('id');
                if(attach_id.indexOf('itil_attachment_') > -1){
                  attach_id = attach_id.split('itil_attachment_')[1];
                  $(_dom).removeAttr('onclick');
                  $(_dom).data('attach-id',attach_id);
                }
              },
              remove_ci_attachment : function(_dom){
                var self = this;
                var delete_url = "/itil/attachments/" + $(_dom).data('attach-id'),
                    auth_token = $("meta[name='csrf-token']").attr('content'),
                    file_count = 0,
                    attach_id,
                    visible_attach;
                if (confirm(DOCUSIGN_TRANSLATION.delete_attachment)) {
                  new Ajax.Request(delete_url, {
                    asynchronous: true,
                    evalScripts: true,
                    method: 'delete',
                    parameters: 'authenticity_token=' + encodeURIComponent(auth_token),
                    onSuccess:  function(response) {
                      $("#docusign_users ul.attachment_list li.itil_attachment_" + $(_dom).data('attach-id')).prev('input').remove();
                      $("#docusign_users ul.attachment_list li.itil_attachment_" + $(_dom).data('attach-id')).remove();
                      visible_attach = $(self.ci_attachment).parents('li:visible');
                      $(visible_attach).each(function(_i,_e){
                        attach_id = $(_e).attr('id');
                       if(attach_id.indexOf('itil_attachment_') > -1)
                          file_count++;
                      });
                      if(file_count -1 <= 0)
                        $('#esign_btn,#renewal_esign_btn').attr('disabled',true).addClass('disabled');
                    }
                  });
                }
              },
              attachAllEvents : function(){
                var self = this;
                $(this.ruleElement).parent().find(".addchoice").off("click");
                $(this.ruleElement).parent().find(".addchoice").on('click', function(){
                  $(self.ruleElement).append(self.addDOM());
                  self.attachAutocompleteEvents(self.fieldsetLastEle);
                });
                $(this.ruleElement).on("click", ".delete", function(){
                  self.removeDOM(this);
                })
                $(document).on('click', self.docusign_submit, function(){
                  if($("#docusign_users form").valid())
                    $(this).attr('disabled',true).addClass('disabled');
                });
                this.attachSortableEvents();
                this.attachBlurEvents();
                this.attachAutocompleteEvents();
                this.invokePageLevelFns();
                this.attachFormSubmit();
              },
              init : function(){
                var self = this;
                this.domSize = 0;
                $('#esign_btn,#renewal_esign_btn').off("click");
                $('#esign_btn,#renewal_esign_btn').on('click', function(){
                  var ele = $(this);
                  setTimeout(function(){
                    ele.attr('disabled',true).addClass('disabled');
                  });
                  self.reinit();
                });
                $(document).on("hidden.bs.modal","#docusign", function(){
                  $('#esign_btn,#renewal_esign_btn').attr('disabled',false).removeClass('disabled').data('freshdialog').destroy();
                  $("#docusign.modal").off("dismiss.modal").removeData("model").removeData("source").remove();
                });
                $(this.ci_attachment).livequery(this.ci_attachment, function(){
                  self.modify_attach_btn($(this))
                });
                $(document).on('click', this.ci_attachment, function(){
                  if($(this).parents('li').attr('id').indexOf('itil_attachment_') > -1)
                    self.remove_ci_attachment($(this));
                });
              },
              reinit: function(){
                var self = this;
                this.attachAllEvents();
                $('#signing_order').prop("checked", false).trigger("change");
                $('#docusign_users .attachment_list input[type="checkbox"]').prop("checked", false).trigger("change");
                $(this.ruleElement).find('select').prev().remove();
                $(this.ruleElement).find('select').select2();
                $(this.ruleElement).parents("form").find("label.error").remove();
                $(this.fieldsetElement).remove();
                self.domSize = 0;
                $.each(DOCUSIGN_VARIABLES,function(_i,_e){
                  if(_e.mail){
                    $(self.ruleElement).append(self.addDOM(_e));
                    self.attachAutocompleteEvents(self.fieldsetLastEle);
                  }
                });
                if(self.domSize == 0)
                  $(self.ruleElement).append(self.addDOM());
                self.attachAutocompleteEvents(self.fieldsetLastEle);
                if($(self.cloud_attachment).length)
                  $("div.muted.cloud_message").show();
                else
                  $("div.muted.cloud_message").hide();
              }
            };
            return {
              init: function(){
                helperObj.init();
              }
            }
        })();
        DocuSign.init();
  });
}(window.jQuery);  
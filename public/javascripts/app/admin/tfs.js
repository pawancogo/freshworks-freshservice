var TFS = ProtoClass.create({
  init: function(private_host) {  
    TFS_URLS = {
      show: private_host + "/ticket_field_suggester/fetch_fields",
      toggle: private_host + "/ticket_field_suggester/toggle",
      save: private_host + "/ticket_field_suggester/save"
    };

    selected_filters = $H();
    tfs.load_fields_and_select_box();

    jQuery(document).off('.ticket_field_suggester');
    
    jQuery("#tfs_toggle").on('change',function(){
      tfs.feature_enabled = jQuery('#tfs_toggle').prop('checked');
      tfs.ajaxRequest({ 
        type: 'PATCH', 
        url: TFS_URLS.toggle
      }).then(jQuery.proxy(function(response){
        jQuery('#selected_fields').toggleClass('disabled', response.status);
        toastr.success(response.msg);
        jQuery('#selected_fields, #add_field_fieldset').toggleClass('disabled', !tfs.feature_enabled);
        jQuery('.ticket_fields i').toggleClass('disabled', !tfs.feature_enabled);
      }, this));
    });

    jQuery(document).on('click.ticket_field_suggester','.tfs_rounded',function(ev){
      // more than one field should be present
      if(jQuery('#selected_fields td').length > 1){
        var val = jQuery(this).parent().data("value");
        jQuery("[data-id ="+val+"]").children("[type=checkbox]").attr("checked",false);
        jQuery(this).parents("tr").remove();
        tfs.update_fields(_.map(jQuery('#selected_fields td'), function(e){ return jQuery(e).data('value') }));
      }else{
        toastr.error(I18n.translate("js_translations.tfs.fields_requirement"));
      }
    });

    this.feature_enabled = jQuery('#tfs_toggle').prop('checked');
    jQuery('#selected_fields, #add_field_fieldset').toggleClass('disabled', !this.feature_enabled);
  },
  ajaxRequest: function(options) {
    var jsonAjax = { type: 'GET' };
    jQuery.extend(jsonAjax, options);
    return new Promise(function(resolve, reject){
      if(!navigator.onLine) {
        reject({errorCode: "no_internet"});
      } else {
        jsonAjax.success = function(data) {
          resolve(data);
        };
        jsonAjax.error = function(err,err2,err3) {
          console.log(err);
          reject(err);
        };
        privateApiAjax(jsonAjax);
      }
    });
  },
  load_fields_and_select_box: function() {
    tfs.ajaxRequest({url: TFS_URLS.show }).then(function(response) {
      jQuery('.multiselect_checkbox_wrapper').multiselect_checkbox_wrapper({ 
        name: 'fields', 
        button_name: I18n.t('js_translations.tfs.add_fields'),
        tfs: true, 
        options: tfs.get_json_of_fields(response["eligible_fields"]), 
        applyBtn: tfs.fields_applyBtn, 
        cancelBtn: "",
        onSearch: tfs.searching,
        apply_btn_name: I18n.t('js_translations.save')
      });

      tfs.load_table(response["fields"]);
    });
  },
  update_fields: function(fields){
    tfs.ajaxRequest({ 
      type: 'POST',
      url : TFS_URLS.save,
      data: ItilUtil.jsonStringifyWrapper({ fields: fields })
    }).then(function(response){
      toastr.success(response.status);
    });
  },
  load_table: function(fieldsarr) {
    jQuery("#selected_fields").empty();
    for (var key in fieldsarr) { 
      jQuery("#selected_fields").append("<tr><td data-value="+key+" class='field_row'><i data-val="+fieldsarr[key]+" class='tfs_rounded rounded-minus-icon'></i>" + fieldsarr[key] + "</td></tr>");
      jQuery("[data-id ="+key+"]").children("[type=checkbox]").attr("checked",true);
    }
    selected_filters.set("fields",fieldsarr);

    // no fields are present in config so select all by default
    if(!this.fieldsPresent){
      jQuery('#add_field_fieldset input[type="checkbox"]').attr('checked', true);
    }

    jQuery('.ticket_fields i').toggleClass('disabled', !this.feature_enabled);
  },
  get_json_of_fields: function(fieldsarr) {
    var tkt_fields = [];
    var temp_json;
    for(var key in fieldsarr){ 
      temp_json = { "type": "fields" };
      temp_json["name"] = fieldsarr[key];
      temp_json["value"] = key;
      tkt_fields.push(temp_json);
     }
     return tkt_fields;
  },
  update_fields_table: function(){
    var selected_final= {};
    _.map(jQuery(this.dropdown).find('input:checked'), function(e){ selected_final[jQuery(e).val()] = jQuery(e).parent().find(".content").text();});
    selected_filters.set(this.name,selected_final);
    tfs.load_table(selected_final);
  },
  fields_applyBtn: function(ev) {
    var fields = _.map(this.dropdown.find('input:checked'), function(i){ return jQuery(i).attr('value') });
    if(fields.length){
      tfs.update_fields(fields);
      tfs.update_fields_table.call(this);
    }else{
      toastr.error(I18n.translate("js_translations.tfs.fields_warning"));
    }
  },
  searching: function(ev,filtered) {
    var selected = selected_filters.get(this.name);
    _.each(filtered, jQuery.proxy(function(e){
      tobechecked = selected.hasOwnProperty(e.value)
      this.dropdown.append(jQuery('<li data-id="'+e.value+'"><input data-type="'+e.type+'" type="checkbox" '+(_.include(selected, e.value.toString()) ? 'checked': '')+' value="'+e.value+'" /><span data-ellipsis="true" class="content" title="'+e.name+'"> '+e.name+'</span></li>').attr("checked",tobechecked));
    }, this));
    ItilUtil.handleEllipsis();
  }
});
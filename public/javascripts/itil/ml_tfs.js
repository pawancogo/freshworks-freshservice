var TicketFieldsPredictor = {
  init_tfs: function(toggle_prediction_state){
    this.attachEventHandlers();
    this.setTicketFieldValues(toggle_prediction_state);
  },
  isFieldEnabled : function(ele){
    return !(ele.prop("readonly") || ele.attr("disabled"));
  },
  setTicketFieldValues: function(show_predicted){
    var li_elem, original_value, predicted_value, fieldElem;
    var _this = this;
    jQuery('#TicketPropertiesFields').children('.ml_predicted').each(function () {
      li_elem = jQuery(this);
	    original_value = li_elem.data('originalValue');
      predicted_value = li_elem.data('mlPrediction');   
      if(show_predicted && predicted_value){
        if(li_elem.hasClass('default_category')){
          var catVal =  (original_value.category_val && typeof original_value.category_val == "object") ? original_value.category_val.val : original_value.category_val;
          var subCatVal = (original_value.subcategory_val && typeof original_value.subcategory_val == "object") ? original_value.subcategory_val.val : original_value.subcategory_val;
          var itemVal = (original_value.item_val && typeof original_value.item_val == "object") ? original_value.item_val.val : original_value.item_val;
          if(!catVal){
            fieldElem = li_elem.children('input.select2, select');
            if(_this.isFieldEnabled(fieldElem)){
              fieldElem.val(predicted_value.category_val).trigger('change');
            }else{
              li_elem.removeClass('ml_predicted');
            }
          }
          if(!subCatVal){
            fieldElem = li_elem.children('div.level_2').children('input.select2, select');
            if(_this.isFieldEnabled(fieldElem))
              fieldElem.val(predicted_value.subcategory_val).trigger('change');
          }
          if(!itemVal){
            fieldElem = li_elem.children('div.level_3').children("input.select2, select")
            if(_this.isFieldEnabled(fieldElem))
              fieldElem.val(predicted_value.item_val).trigger('change');
          }
        }else if(predicted_value != null && (original_value == null || li_elem.hasClass('default_priority') || li_elem.hasClass('default_urgency') || li_elem.hasClass('default_impact'))){   //suggestion for default field or empty fields
          fieldElem = li_elem.children('select');
          if(_this.isFieldEnabled(fieldElem)){
            fieldElem.val(predicted_value).trigger('change');
          }else{
            li_elem.removeClass('ml_predicted');
          }
        }
      }else{
        li_elem.removeClass('ml_predicted');
        if(_.isObject(original_value) && li_elem.hasClass('nested_field')){
          li_elem.find('select, input.select2').each(function(i, el){
            var origVal = typeof original_value[jQuery(el).data('domhelper-name') + '_val'] == "object" ? original_value[jQuery(el).data('domhelper-name') + '_val']["val"] : original_value[jQuery(el).data('domhelper-name') + '_val'];
            jQuery(el).select2('val', origVal).trigger('change');
          });
        }else{
          li_elem.children('select, input.select2').select2('val', original_value).trigger('change');
        }
      }     
    });
  },
  updateTicketSidebar: function(removeToggle){
    jQuery('#ml_fields_predicted').remove();
    jQuery("#TicketProperties li").removeClass("ml_predicted");
    if(removeToggle){
      jQuery('.toggle_prediction_state').hide();
    }
  },
  attachEventHandlers: function(){
    // For page scroll to ticket properties on click of flag on sidebar
    jQuery('#ml_fields_predicted').on('click', function(){
      jQuery.scrollTo('#TicketProperties');
    });
    // Destroy elements after update is clicked for first time and reset class
    jQuery('#helpdesk_ticket_submit_dup, #helpdesk_ticket_submit').on('click', jQuery.proxy(function(){
      if(jQuery('#ml_prediction').length && jQuery('#ml_prediction').prop('checked') === true){
        // prediction is enabled and on update, remove all ml related DOM
        this.updateTicketSidebar(true);
      }
    }, this));
  }
}



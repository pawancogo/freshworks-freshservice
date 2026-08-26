var DependentSelect ={};
DependentSelect.toTreeString = function(field){
  var str = "";
  jQuery.each(field.choices, function(index, choice) {
    str += choice.value + "\n";
    if(field.fields.length != 0 && choice.dependent_ids.choice.length != 0 ) {
      str = DependentSelect.childChoices(field.fields[0], choice.dependent_ids.choice, str, 1)
    }
  });
  return str;
}

DependentSelect.childChoices = function(field, parent_choice_ids, str, level){
  jQuery.each(field.choices, function(index, choice) {
    if(jQuery.inArray(choice.id, parent_choice_ids) != -1) {
      for(var i=0;i<level;i++)
        str += "\t";
      str += choice.value + "\n";
      // str += "\t".repeat(level) + choice.value + "\n";
      if(field.fields.length != 0 && choice.dependent_ids.choice.length != 0) {
        str = DependentSelect.childChoices(field.fields[0], choice.dependent_ids.choice, str, level+1)
      }
    }
  });
  return str;
}

DependentSelect.removeTabs = function(text){
  return text.replace(/[\t\r]/g, '').fs_strip();
}

DependentSelect.sanitizeString = function(str){
  var new_str = "";
  parent_level = -1;
  var MAX_LEVEL = 2;
  str.split("\n").each(function(choice_str, index){
    var current_level = DependentSelect.findLevel(choice_str);
    var value = DependentSelect.removeTabs(choice_str);
    var temp_max_level = parent_level + 1;
    temp_max_level = (temp_max_level > MAX_LEVEL) ? MAX_LEVEL : temp_max_level;
    if(current_level <= temp_max_level){
      new_str += choice_str + "\n";
      parent_level=current_level;
    }
  });
  return new_str;
}

DependentSelect.findLevel = function(choice_string){
  return (choice_string.replace(/\t*$/, '').match(/\t/g) || []).length;
}
DependentSelect.formFieldsArray = function(f_json,f_array){
  f_array.push(f_json);
  if(f_json.fields != undefined && f_json.fields.length > 0)
    f_array = DependentSelect.formFieldsArray(f_json.fields[0], f_array);
  return f_array;
}
DependentSelect.createChoiceObject = function(value, level, index){
  var obj = {}
  obj.value = value;
  obj.id = obj.value + "_" + index;
  obj.position = index + 1;
  obj.level = level;
  obj.dependent_ids = {choice : []};
  return obj;
}
DependentSelect.handleAction = function(fields_array,max_level_present,MAX_LEVEL){
  jQuery.each(fields_array,function(index,field){
    if(field.id){
      if(max_level_present){
        field.action = "edit"; 
      }
      else{
        if(index + 1 == MAX_LEVEL){
          field.action = "delete";
          field.deleted = true;
          // field.label = "";
        }
        else if(index + 2 == MAX_LEVEL){
          if(field.fields[0].id == null ){
            field.fields=[];
          }
        }
        else if(index + 2 == MAX_LEVEL){
          if(field.fields[0].id == null ){
            field.fields=[];
          }
        }
      }
    }
    else{
      if(max_level_present)
        field.action = "create";
      else{
        if(index + 2 == MAX_LEVEL){
          field.fields=[];
        }
      }
    }
  });
}
DependentSelect.toTreeObject = function(str, feed_json){
  var fields_array = [];
  var parent_choices = [];
  var previous_level = -1;
  var top;
  var MAX_LEVEL = 3;
  var max_level_present = false;
  // fields_array.push(feed_json);
  // if(feed_json.fields[0])
  fields_array = DependentSelect.formFieldsArray(feed_json,fields_array);
  // if(fields_array.length == 1){ // Its a fresh field. We have to populate atleast 2 children fields for Nested Dropdowns
  //   fields_array[1] = fields_array[2] = fields_array[0];
  // }
  for (i=fields_array.length; i< MAX_LEVEL; i++){
    fields_array.push(jQuery.extend(true,{}, fields_array[i-1]))
    fields_array[i].fields = [];
    fields_array[i].id= null;
    fields_array[i].name=null;
    fields_array[i].parent_id=null;
    fields_array[i].column_name=null;
    fields_array[i-1].fields.push(fields_array[i]);
  }
  jQuery.each(fields_array,function(index,field){
    field.choices = [];
    // if(index + 1 == MAX_LEVEL)
    //   max_level_present = true;
    // jQuery.each(field.choices,function(index,choice_field){
    //   choice_field._destroy = true;
    // });
  });
  str.split("\n").each(function(choice_str, index){
    var current_level = DependentSelect.findLevel(choice_str);
    if(current_level == MAX_LEVEL - 1){
      max_level_present = true;
    }
    var value = DependentSelect.removeTabs(choice_str);
    if(value.length > 0) {
      var choice = DependentSelect.createChoiceObject(value, current_level, index);
      var field = fields_array[current_level];
      field.choices.push(choice);
      if(parent_choices.length != 0) {
        top = parent_choices.length - 1;
        if(current_level <= previous_level){
          while(parent_choices.length > 0 && current_level <= parent_choices[top].level){
            parent_choices.pop();
            top--;
          }
          previous_level = (parent_choices.length == 0) ? -1 : parent_choices[top].level;
        }
        if(parent_choices.length != 0){
          var parent = parent_choices[top];
          parent.dependent_ids.choice.push(choice.id);
        }
      }
      parent_choices.push(choice);
      previous_level = current_level;
    }
  });
  DependentSelect.handleAction(fields_array,max_level_present,MAX_LEVEL);
  // if(is_freshField && !max_level_present){
  //   fields_array[MAX_LEVEL - 2].fields = [];
  // }
  // if(is_freshField && max_level_present){
  //   fields_array[MAX_LEVEL - 1].action = "create";
  // }
  // if(!is_freshField && !max_level_present){
  //   fields_array[MAX_LEVEL - 1].action = "destroy"
  // }
}

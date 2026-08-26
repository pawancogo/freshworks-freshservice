var serviceItemDependencies = {
    //serializeNormalize args has value normalizeResponse or serializeResponse method names to handle nested section plugin response
    serializeNormalizeDependentFieldResponse(field, serializeNormalize) {
        var self = this;
        if(field.field_options.dependent === 'true') {
            self[serializeNormalize](field);
        } else if(field.field_options.isSection === 'true') {
            field.fields.forEach(function(childField) {
                if(childField.field_options.dependent === 'true'){
                    self[serializeNormalize](childField);
                }
            })
        }
    },

    /**
     * normalize response from BE to nested_column plugin readable format
     * updating nested_option values from dependent_ids.choice
     */
     normalizeResponse: function(fields) {
        var self = this;
        fields.admin_choices =  fields.choices.map(function(sectionChoice) {
            sectionChoice.label = sectionChoice.value;
            //display_id is required to do undo action in nested section plugin
            sectionChoice.display_id = sectionChoice.id;
            if(sectionChoice.dependent_ids && !sectionChoice.dependent_ids.choice) {
                sectionChoice.dependent_ids.choice = [];
            }
            sectionChoice.nested_options = sectionChoice.dependent_ids.choice.map(function(nestedChoiceId) {
                var nestedChoiceField =  self.singleLevelParser(fields.fields[0].choices, nestedChoiceId);
                if(nestedChoiceField.dependent_ids && !nestedChoiceField.dependent_ids.choice) {
                    nestedChoiceField.dependent_ids.choice = [];
                }
                nestedChoiceField.nested_options = nestedChoiceField.dependent_ids.choice.map(function(subNestedChoiceId) {
                    var subNestedChoiceField = self.singleLevelParser(fields.fields[0].fields[0].choices, subNestedChoiceId);
                    if(subNestedChoiceField.dependent_ids && subNestedChoiceField.dependent_ids.choice === null) {
                        subNestedChoiceField.dependent_ids.choice = [];
                    }
                    return subNestedChoiceField;
                })
                return nestedChoiceField;
            })
            return sectionChoice;
        });
    },

    /**
     * serialize response from nested_column plugin to formserv format
     * updating dependent_ids.choice ids from nested_option values 
     */
    serializeResponse: function(field) {
        if(field.admin_choices) {
          //updating dependent choice ids from nested section plugin returns nested options
          serviceItemDependencies.updateDependencyIdsFromNestedOptions(field.admin_choices);
          serviceItemDependencies.serializeNestedPluginResponse(field);
        } else {
          //Else block will come only in new field when user submits form without clicking add choices in enhanceNestedSectionInSR flag enabled case
          serviceItemDependencies.removeIdAndAddTempId(field);
        }
    },

    singleLevelParser: function(choice, nestedChoiceId) {
        var dependentChoice =  choice.find(function(nestedChoice) {
            return nestedChoice.id === nestedChoiceId;
        })
        //display_id is required to do undo action in nested section plugin
        dependentChoice.display_id = dependentChoice.id;
        dependentChoice.label = dependentChoice.value;
        return dependentChoice;
    },

    /**
     * removing id for each choices in UI before saving it for new section field
     */
    removeIdAndAddTempId: function(sourceData) {
        var sectionChoices = sourceData.choices;
        for(var choice of sectionChoices) {
            //id will be generated only for textarea
            if(choice.id) {
                choice.dataTempId = choice.id;
                delete choice.id;
            }
        }
        if(sourceData.fields[0]) {  
            this.removeIdAndAddTempId(sourceData.fields[0]);
        }
    },

    //formserv needs position for any new choice added which nested section plugin doesn't generate
    requiredKeyOptionsforFormServ: function(sectionChoice, subSectionChoice, position) {
        subSectionChoice.position = ++position;
        if(subSectionChoice.dataTempId) {
            //generating unique id for dataTempId to differentiate dependent choice ids
            subSectionChoice.dataTempId = ItilUtil.generateUniqueId(16, true);
        }
        if(!subSectionChoice._destroy) {
            sectionChoice.dependent_ids.choice.push(subSectionChoice.id || subSectionChoice.dataTempId);
        }
    },

    updateDependencyIdsFromNestedOptions: function(sectionFieldChoices) {
        var position = 0;
        var self = this;
        sectionFieldChoices.forEach(function(sectionChoice) {
            var label = sectionChoice.label;

            //level and position is required for formserv as plugin is not returning this
            sectionChoice.position = ++position;
            sectionChoice.level = 1;
            sectionChoice.dependent_ids = { choice: []};
            sectionChoice.nested_options.forEach(function(subSectionChoice) {
                subSectionChoice.level = 2;
                self.requiredKeyOptionsforFormServ(sectionChoice, subSectionChoice, position, label)
                if(subSectionChoice.nested_options) {
                    subSectionChoice.dependent_ids = { choice: [] };
                    subSectionChoice.nested_options.forEach(function(option) {
                        option.level = 3;
                        self.requiredKeyOptionsforFormServ(subSectionChoice, option, position)
                    });
                }
            })
        })
        return sectionFieldChoices;
    },

    serializeNestedPluginResponse: function(sourceData) {
        //For a new nested field, Removing the child-level fields[0] object if user doesn't fill any value in 3rd level, 
        //as it throws an error when saving since the field object does not have a label and value."
        if(sourceData.fields[0].fields[0] && !sourceData.fields[0].fields[0].label) {
            sourceData.fields[0].fields = []
        }
        //assigning first level choice values directly from plugin
        sourceData.choices = sourceData.admin_choices;

        //emptying second and third level choice values as plugin gives updated choice values
        var firstLevelSection = sourceData.fields[0];
        firstLevelSection.choices = [];
        if(firstLevelSection.fields[0]) {
            firstLevelSection.fields[0].choices = [];
        }

        //copying choice value from nested section plugin to Sr fields structure choices
        sourceData.choices.forEach(function(sectionFieldChoice) {
            var sectionChoiceNestedOptions = sectionFieldChoice.nested_options;
            firstLevelSection.choices.push(...sectionChoiceNestedOptions);
            sectionChoiceNestedOptions.forEach(function(sectionChoiceNestedOption) {
                var subSectionNestedOptions = sectionChoiceNestedOption.nested_options;
                if(subSectionNestedOptions && subSectionNestedOptions.length) {
                    if(!firstLevelSection.fields[0]) {
                        firstLevelSection.fields[0] = {choices:[]};
                    }
                    firstLevelSection.fields[0].choices.push(...subSectionNestedOptions);
                }
                delete sectionChoiceNestedOption.nested_options;
            })
            delete sectionFieldChoice.nested_options;
        })
        delete sourceData.admin_choices;
    }
}
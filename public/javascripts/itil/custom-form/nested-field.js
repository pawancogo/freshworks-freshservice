(function ($) {
	window.CustomNestedField = function (element, options) {
		var defaults = {
			addStatus : '#addstatus'
		};
		this.nestedTree       = new NestedField("");
		this.statusChoice     = {};
		options = $.extend(options, defaults);
		CustomDropdown.call(this, element, options);
		$.extend(this.settings.fieldTemplate, {
	        levels:               []
        });
		return this;
	};

	CustomNestedField.prototype = {
        initializeNestedField: function () {
            $("#nestedTextarea").tabby(); //Tab function
            if (this.settings.currentData.field_type === "nested_field") {
                this.nestedTree.readData(this.settings.currentData.admin_choices);
                $("#nestedTextarea").val(this.nestedTree.toString());
                $("#nest-category").html(this.nestedTree.getCategory());
                this.onCategoryChange($('#nest-category'));
                this.onSubCategoryChange($('#nest-subcategory'));
            }
		},
		getProperties: function () {
			if ($(this.element).data('fresh')) {
				var freshField  = this.settings.fieldTemplate,
                    text        = "category 1 \n" +
                                    "\tsubcategory 1\n" +
                                    "\t\titem 1\n" +
                                    "\t\titem 2\n" +
                                    "\tsubcategory 2\n" +
                                    "\t\titem 1\n" +
                                    "\t\titem 2\n" +
                                    "\tsubcategory 3\n" +
                                    "category 2 \n" +
                                    "\tsubcategory 1\n" +
                                    "\t\titem 1\n" +
                                    "\t\titem 2\n";
					freshField.field_type		= $(this.element).data('field-type');
					freshField.dom_type			= $(this.element).data('type');
					// freshField.type          = 'dropdown';
					freshField.admin_choices	= text;
					freshField.label			= "Untitled";
					freshField.label_in_portal	= "";
					freshField.levels			= [
													{level: 2, label: "", label_in_portal: ""},
													{level: 3, label: "", label_in_portal: ""}
												];
					this.settings.currentData	= $.extend({}, freshField);
			}
			return this.settings.currentData;
		},
        setProperties: function () {
            CustomField.prototype.setProperties.call(this);
						this.settings.currentData.admin_choices = $('#nested-column-wrap:visible #nested_column_data').data('choices') || this.settings.currentData.admin_choices;
						this.nestedTree.third_level = this.hasThirdLevelChoice(this.settings.currentData.admin_choices);
            this.getAllLevels();
            return this.settings.currentData;
        },
		getAllChoices: function (dom) {
			var nestedText = $('#nestedTextarea').val();
			
			if(nestedText === undefined){ // edit mode
				return this.settings.currentData.get('admin_choices');
			}
			else if(nestedText){ // new mode
				if($('#nested-column-wrap').is(':visible')){
					return $('#nested-column-wrap:visible #nested_column_data').data('choices');
				}
				else{
					this.nestedTree.readData(nestedText);
					return this.nestedArrayToHash(this.nestedTree.toArray());
				}
			}

			this.nestedTree.readData(nestedText);
			return this.nestedTree.toArray();
        },

        // Array of Arrays to new Hash format with nested_options
        nestedArrayToHash: function (nestedArray){
			var data = [];
			function pushItem(target, val){
			    target.push({
			        label: val[0],
			        value: val[0],
							dataTempId: CustomNestedField.prototype.extractUniqId(val[0]),
			        nested_options: []
			    });
			}
			nestedArray.each(function(item, level1index){
			   pushItem(data, item); // level1 choices
			    if(item[2]){
			        item[2].each(function(item2, level2index){
			            pushItem(data[level1index].nested_options, item2); // leve2 choices
			            if(item2[2]){
			                item2[2].each(function(item3){
			                    pushItem(data[level1index].nested_options[level2index].nested_options, item3); // level3 choices
			                });
			            }
			        });
			    }
			});

			return data;
		},

		hasThirdLevelChoice: function(choices){
			if(!choices || typeof choices === 'string') return false;

			var hasThirdLevel = false;
			choices.forEach(function(level1){
				if(level1.nested_options && level1.nested_options.length && !hasThirdLevel){
					level1.nested_options.forEach(function(level2){
						if(level2.nested_options && level2.nested_options.length && !hasThirdLevel){
							hasThirdLevel = level2.nested_options.some(function(level3) { return level3._destroy !== 1 });
							// hasThirdLevel is set to 'true' if atleast one of the level3 items is not set to deleted.
							// If all of the level3 items are marked as deleted, hasThirdLevel will be false.
						}
						else return;
					});
				}
				else return;
			});
			return hasThirdLevel;
		},

		getAllLevels: function () {
			this.settings.currentData    = $H(this.settings.currentData);
			levels = this.settings.currentData.get("levels");
			action = (this.settings.currentData.get("level_three_present")) ? ((this.nestedTree.third_level) ? "edit" : "delete") : "create";

			if(this.settings.currentData.get("default_field_type")){
				if(!this.nestedTree.third_level){
					action = "edit";
				}
			}

			if (levels.length < 2) levels.push({level: 3});
			if (!this.settings.currentData.get("level_three_present") && !this.nestedTree.third_level && (this.settings.currentData.get("default_field_type") == undefined)){
				// pop handled for custom fields
				levels.pop();
			}

			if((this.settings.currentData.get("custom_form_type") == 'ticket') && this.settings.currentData.get("default_field_type") && !this.nestedTree.third_level && this.settings.currentData.get('levels')[1] != undefined){
				// pop handled for default category field and when form type of ticket
				levels.pop();
			}

			this.settings.currentData.set("levels", levels.map(function (item) {
			  return {
			    label           : escapeHtml($("#agentlevel" + item.level + "label").val()),
			    label_in_portal : escapeHtml($("#customerslevel" + item.level + "label").val()),
			    description     : '',
			    level           : item.level,
			    id              : (item.id || null),
			    position        : 1,
			    type            : 'dropdown',
			    action          : (item.level === 3) ? action : "edit"
			  }
			}));

			this.settings.currentData = this.settings.currentData.toObject();
		},
		showNestedTextarea: function () {
            var effect      = 'slide',
                options     = { direction: 'top' },
                duration    = 500;
            $('#nestedFieldPreview').slideToggle();
            $('#nestedEdit').slideToggle().focus();
		},
		nestedFieldValidation: function () {
			$.validator.addMethod("nestedTree", $.proxy(function (value, element, param) {
				_condition = true;
				if (this.settings.currentData['field_type'] === "nested_field") {
				  this.nestedTree.readData(value);
				  _condition = this.nestedTree.second_level;
				}
				return _condition;
			}, this), translate.get('nested_tree_validation'));

			$.validator.addMethod("uniqueNames", $.proxy(function(value, element, param) {
				_condition = true;
				levels = [1, 2, 3];
				if (this.settings.currentData['field_type'] === "nested_field") {
				  current_level = $(element).data("level");
				  levels.each(function (i) {
				    if(current_level === i || !_condition) return;
				    _condition = ($("#agentlevel"+i+"label").val().fs_strip().toLowerCase() != $(element).val().fs_strip().toLowerCase())
				  });
				}
			return _condition;
			}, this), translate.get("nested_unique_names"));  
		},
		getNestedTextareaChoicesAsObj() {
			var nestedTree = new NestedField('');
			nestedTree.readData(jQuery('#nestedTextarea').val());
			return CustomNestedField.prototype.nestedArrayToHash(nestedTree.toArray());
		},
		extractUniqId(value) {
			var uniqId = '';
			for (var i = 0; i < value.length; i++) {
				uniqId += value.charCodeAt(i);
			}
			return uniqId;
		},
		isThirdLevelPresent() {
			return this.hasThirdLevelChoice($('#nested-column-wrap:visible #nested_column_data').data('choices') || this.getNestedTextareaChoicesAsObj());
		},
		getValidationRules: function () {
			this.settings.currentData.level_three_present = this.hasThirdLevelChoice(this.settings.currentData.admin_choices);
			var rules = CustomField.prototype.getValidationRules.call(this),
				nestedValidationRules = {
					rules: {
						"agentlabel": {
							"required":{
								depends: function(element){ return ($("#NestedFieldLabels").css("display") != "none") }
							},
							"uniqueNames": true
						},
						"customerslabel": {
							"required":{
								depends: function(element){ return ($("#NestedFieldLabels").css("display") != "none") }
							}
						},                          
						"agentlevel2label": {
							"required":{
								depends: function(element){ return ($("#NestedFieldLabels").css("display") != "none") }
							},
							"uniqueNames": true
						},
						"customerslevel2label": {
							"required":{
								depends: $.proxy(function(element) {
									return this.dialogDOMMap['visible_in_portal'].prop('checked') || this.dialogDOMMap['visible_in_approvals_page'].prop('checked');
								}, this)
							}	
						},                          
						"agentlevel3label": {
							"required":{
								depends: $.proxy(function(element){
									return ($("#NestedFieldLabels").css("display") != "none") && this.isThirdLevelPresent();
								}, this)
							},
							"uniqueNames": true
						},
						"customerslevel3label": {
							"required":{
								depends: $.proxy(function(element) {
									return (this.dialogDOMMap['visible_in_portal'].prop('checked') || this.dialogDOMMap['visible_in_approvals_page'].prop('checked')) && this.isThirdLevelPresent();
								}, this)
							}
						},
						"nestedTextarea": {
							"required": {
								depends: function(element){ return ($("#NestedFieldLabels").css("display") != "none") }
							},
							"nestedTree": true
						}
					},
					messages: {
						"agentlevel3label": {
							required: translate.get('nested_3rd_level')
						},
						"customerslevel3label": {
							required: translate.get('nested_3rd_level')
						}
					}
				}
			this.nestedFieldValidation();
			return $.extend(true, {}, rules, nestedValidationRules);
		},
		backToPreview: function () {
			this.nestedTree.readData($('#nestedTextarea').val());
			$("#nest-category").html(this.nestedTree.getCategoryEscaped()).trigger("change");
			setTimeout(this.showNestedTextarea, 200);
		},
		onCategoryChange: function ($this) {
			$("#nest-subcategory").html(this.nestedTree.getSubcategoryEscaped(
                                        $this.children('option:selected').text()
                                    )).trigger("change");
		},
		onSubCategoryChange: function ($this) {
			$("#nest-item").html(this.nestedTree.getItemsEscaped(
                                    $("#nest-category option:selected").text(),
                                    $this.children("option:selected").text()
                                ));
		},
		attachEvents: function () {
			//Nested Field start
			CustomField.prototype.attachEvents.call(this);
			this.initializeNestedField();
			$(document).on('click.dialog-events', '#nested-edit-button', $.proxy(function (e) {
				e.stopPropagation();
				this.showNestedTextarea();
				$('.modal-body').animate({scrollTop : $("#nestedEdit").position().top},200);
				return false;
			}, this));

			$(document).on('click.dialog-events', '#nestedDoneEdit', $.proxy(function (e) {
				e.stopPropagation();
				if($('#nestedTextarea').valid())
					this.backToPreview();
				return false;
			}, this));

			$(document).on('change.dialog-events', '#nest-category', $.proxy(function (e){
				e.stopPropagation();
				this.onCategoryChange($(e.target));
				return false;
			}, this));

			$(document).on('change.dialog-events', '#nest-subcategory', $.proxy(function (e){
				e.stopPropagation();
				this.onSubCategoryChange($(e.target));
				return false;
			}, this));
			//Nested Field end
		},
		/**
		 * Performs a deep merge of two arrays, combining items from both arrays.
		 * 
		 * - Updates existing items with nested options.
		 * - Adds new items from the updated array.
		 * - Marks items from the original array as deleted if they are not present in the updated array.
		 * 
		 * @param {Array} originalArray - The original array of items.
		 * @param {Array} updatedArray - The updated array of items.
		 * @return {Array} - The result array with merged items.
		 */
		deepMergeNestedFields(originalArray, updatedArray) {
			var result = [];
			var originalMap = {}; // Map to store items from the original array by ID.
			var updatedMap = {}; // Map to store items from the updated array by ID.
			var originalItem, clonedItem, id;
		
			// Populate originalMap with items from the original array.
			originalArray.forEach(function(item) {
				id = item.id || item.dataTempId;
				if (id) originalMap[id] = item;
			});

			// Process each item in the updated array.
			updatedArray.forEach(function(item) {
				id = item.id || item.dataTempId;
				if (id) updatedMap[id] = item; // Map updated item by ID.
		
				// Check if the item exists in the original array.
				originalItem = originalMap[id];
				if (originalItem) {
					// If both items have nested options, perform a deep merge on them.
					if (item.nested_options && originalItem.nested_options) {
						item.nested_options = this.deepMergeNestedFields(originalItem.nested_options, item.nested_options);
					}
					result.push(item); // Add the updated item to the result.
				} else {
					result.push($.extend(false, {}, item)); // Add new item to the result.
				}
			}, this); // Pass `this` to `forEach` to ensure the context is preserved.
			
			// Process items in the original array that are deleted
			originalArray.forEach(function(item) {
				id = item.id || item.dataTempId;
				if (!updatedMap[id]) {
					// skip processing as we don't show deleted newly added choices in nested fields and dropdown and multi dropdown fields
					if (!item.id) return; // Exit the current iteration

					clonedItem = $.extend(false, {}, item);
					clonedItem._destroy = 1; // Mark item as deleted.
					clonedItem.enableUndo = true; // Enable undo functionality for the deleted item.
					if (item.nested_options && item.nested_options.length > 0) {
						clonedItem.nested_options = this.markNestedFieldDeleted(item.nested_options); // Mark nested options as deleted.
					}
					result.push(clonedItem); // Add the deleted item to the result.
				}
			}, this); // Pass `this` to `forEach` to ensure the context is preserved.
		
			return result;
		},
		/**
		 * Marks items in the original array as deleted.
		 * 
		 * - Creates a new array with each item marked as deleted.
		 * - Recursively processes nested options.
		 * 
		 * @param {Array} originalArray - The original array of items to be marked as deleted.
		 * @return {Array} - The result array with items marked as deleted.
		 */
		markNestedFieldDeleted(originalArray) {
			var result = [], newItem;
			originalArray.forEach(function(item) {
				newItem = $.extend(false, {}, item);
				newItem._destroy = 1; // Mark item as deleted.
				newItem.disableAddChoice = true;
				
				if (item.nested_options && item.nested_options.length > 0) {
					newItem.nested_options = this.markNestedFieldDeleted(item.nested_options); // Recursively mark nested options as deleted.
				}
				
				result.push(newItem); // Add the marked item to the result.
			}, this); // Pass `this` to `forEach` to ensure the context is preserved.
			return result;
		},
		/**
		 * Recursively generates HTML for pre-populating choices in an editor with proper indentation based on hierarchy levels.
		 * 
		 * This function processes the `data` array to create HTML `<div>` elements, each representing an item or choice. 
		 * The level parameter determines the depth of the item in the hierarchy, affecting its indentation.
		 * 
		 * @param {Array} data - The array of items to process, where each item may include nested options.
		 * @param {number} [level=0] - The current level of depth in the hierarchy, starting from 0. Default is 0.
		 * 
		 * @returns {string} - The generated HTML string representing the items with appropriate indentation.
		 * 
		 * Example:
		 * 
		 * Input: 
		 * [
		 *   {
		 *     id: '1',
		 *     label: 'Category 1',
		 *     nested_options: [
		 *       {
		 *         id: '2',
		 *         label: 'Subcategory 1',
		 *         nested_options: [
		 *           { id: '3', label: 'Item 1' },
		 *           { id: '4', label: 'Item 2' }
		 *         ]
		 *       }
		 *     ]
		 *   },
		 *   { id: '5', label: 'Category 2' }
		 * ]
		 * 
		 * Output: 
		 * '<div id=1 data-new=false>Category 1</div>
		 * <div id=2 data-new=false>&nbsp; &nbsp; Subcategory 1</div>
		 * <div id=3 data-new=false>&nbsp; &nbsp; &nbsp; &nbsp; Item 1</div>
		 * <div id=4 data-new=false>&nbsp; &nbsp; &nbsp; &nbsp; Item 2</div>
		 * <div id=5 data-new=false>Category 2</div>'
		 */
		prePopulateNestedChoicesInEditor(data, level) {
			var output = '', indentation = '', id, isOptionIsNew; // Initialize an empty string to accumulate the HTML output
			
			// Loop through each item in the provided data array
			data.forEach(function(item) {
				if (item._destroy) return;
				// Generate indentation based on the current level
				indentation = '';
				for (var i = 0; i < level * 2; i++) {
					indentation += '&nbsp; ';
				} // Use 4 non-breaking spaces per level of indentation
			
				// Generate a unique ID for the HTML element, using item.id or item.dataTempId
				id = item.id || item.dataTempId;
				isOptionIsNew = item.id ? false : true; // Determine if the option is new based on the presence of an ID
			
				// Append the current item's HTML, including its indentation and a flag indicating if it's new
				output += `<div id=${id} data-new=${isOptionIsNew}>${indentation}${item.label}</div>`;
				
				// Recursively process nested options if they exist and are in an array format
				if (item.nested_options && Array.isArray(item.nested_options) && item.nested_options.length > 0) {
					output += this.prePopulateNestedChoicesInEditor(item.nested_options, level + 1);
				}
			}, this);
			
			return output; // Return the generated HTML string
		},
		
		prePopulateDropdownChoicesInEditor(data) {
			var output = '', itemValue, id, isOptionIsNew; // Initialize an empty string to accumulate the HTML output

			// Loop through each item in the provided data array using forEach
			data.forEach(function(item) {
				if (item._destroy) return; // Skip items marked for destruction
				
				itemValue = item.name || item.value;
				id = item.id || this.extractUniqId(itemValue);
				isOptionIsNew = item.new_added_choice ? true : false;
				output += `<div id=${id} data-new=${isOptionIsNew}>${itemValue}</div>`;
			}, this);
			return output; // Return the generated HTML string
		},
		/**
		 * Parses a collection of child nodes from the editor and converts them into a desired structure.
		 * 
		 * - The function processes each child node to determine its hierarchical level based on indentation.
		 * - It then creates a structured representation of the content, organizing it into nested categories and subcategories.
		 * 
		 * @param {NodeList} childNodes - The list of child nodes to be parsed, typically from an HTML element.
		 * @returns {Object[]} The output structure array representing the parsed content.
		 * 
		 * @example
		 * // Example input: A list of child nodes
		 * 
		 * // Example output: The nested structure array depends on the structure returned from createOptionCb function
		 *  var result = [
		 * 	{
		 * 		{
		 *			name: 'Choice 1',
		 *			id: 117,
		 *			_destroy: false,
		 *			value: 'Choice 1',
		 *			field_type: 'custom_dropdown',
		 *			has_section: true,
		 *			custom_form_type: 'ticket',
		 *			field_options: {
		 *				meta: {
		 *			 		visible_in_approvals_page: false
		 *				},
		 *				section_present: false
		 *			},
		 *			default_field_choice: {},
		 *			defaultSectionVisible: false
		 *		},
		 *		{
		 *			name: 'Choice 2',
		 *			id: 118,
		 *			_destroy: false,
		 *			value: 'Choice 2',
		 *			field_type: 'custom_dropdown',
		 *			has_section: true,
		 *			custom_form_type: 'ticket',
		 *			field_options: {
		 *				meta: {
		 *					visible_in_approvals_page: false
		 *				},
		 *				section_present: false
		 *			},
		 *			default_field_choice: {},
		 *			defaultSectionVisible: false
		 *		}
		 *	}
		 * ];
		 */
		parseEditorContentToDropdownStructure: function(childNodes, choices, createOptionCb) {
			// Initialize an empty array to hold the output structure
			var output = [], textContent, nodeId, masterItem, option, hasChoice;
			function findMasterDataById(nodeId, nodeLabel) {
				var choice = _.find(choices, function(choice){ return (choice.id == nodeId || (choice.value).toLowerCase() == nodeLabel.toLowerCase()) });
				return choice;
			}

			// Iterate over each child node
			childNodes.forEach(function(node) {
				if (node.nodeType !== Node.ELEMENT_NODE) return; // Skip non-element nodes
		
				// Extract and sanitize the text content from the node
				textContent = unescapeHtml(DOMPurify.sanitize(node.textContent.replace('<br>', '').replace(/\u200B/g, '').trim())); // replace the <br> and zerowidthspaces with empty string
				nodeId = node.getAttribute('id'); // Get the ID attribute from the node

				// Skip empty text content after cleaning
				if (!textContent) return;

				// Find the master item based on the ID, label, and indentation level

				masterItem = findMasterDataById(nodeId, textContent);

				// Create an option object based on whether the master item was found
				option = createOptionCb(masterItem, textContent, node);

				// Add the option to the output structure
				hasChoice = _.find(output, function(choice){ return ((choice.value).toLowerCase() == (option.value).toLowerCase()) });
				if (!hasChoice) {
					output.push(option);
				}
			})
			return output; // Return the constructed nested structure
		}
	};
	
	CustomNestedField.prototype = $.extend({}, CustomDropdown.prototype, CustomNestedField.prototype);
})(window.jQuery);